import Metal
import simd

/// Projects posed photos onto an equirectangular canvas with Metal.
nonisolated struct PanoramaStitcher: Sendable {
    /// Panorama width in pixels. The height is half of this.
    var outputWidth = 8192
    /// Rows rendered at once, to bound memory use.
    var stripHeight = 512

    /// Areas that no photo covers are left transparent.
    ///
    /// - Parameters:
    ///   - shots: Photos and their camera poses.
    ///   - centerLongitude: World longitude placed at the image's center.
    ///   - progress: Called with a fraction from 0 to 1.
    @concurrent
    func stitch(
        _ shots: [CapturedShot],
        centerLongitude: Float,
        progress: @Sendable (Double) async -> Void = { _ in }
    ) async throws -> RGBAImage {
        guard !shots.isEmpty else { throw StitchError.noPhotos }
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let accumulate = library.makeFunction(name: "accumulateShot"),
              let resolve = library.makeFunction(name: "resolveStrip") else {
            throw StitchError.metalUnavailable
        }
        let accumulatePipeline = try await device
            .makeComputePipelineState(function: accumulate)
        let resolvePipeline = try await device
            .makeComputePipelineState(function: resolve)

        var textures: [(MTLTexture, MTLTexture)] = []
        var views: [ExposureView] = []
        for shot in shots {
            try Task.checkCancellation()
            let width = Int(shot.intrinsics.imageSize.x)
            let height = Int(shot.intrinsics.imageSize.y)
            let image = try RGBAImage(contentsOf: shot.imageURL,
                                      width: width, height: height)
            let blurred = try image.resized(width: max(1, width / 32),
                                            height: max(1, height / 32))
            textures.append((
                try texture(for: image, device: device),
                try texture(for: blurred, device: device)
            ))
            let smallHeight = max(1, 320 * height / width)
            views.append(ExposureView(
                image: try image.resized(width: 320, height: smallHeight),
                intrinsics: shot.intrinsics.scaled(toWidth: 320,
                                                   height: smallHeight),
                rotation: shot.rotation
            ))
        }
        let corrections = ExposureCompensator().corrections(for: views)
        let seams = try SeamFinder().masks(
            for: views,
            corrections: corrections,
            centerLongitude: centerLongitude
        )
        var photos: [([MTLTexture], ShotUniforms)] = []
        for (index, shot) in shots.enumerated() {
            let masks = try [6, 1].map { radius in
                try texture(for: seams[index].blurred(radius: radius),
                            device: device)
            }
            photos.append((
                [textures[index].0, textures[index].1] + masks,
                uniforms(for: shot, correction: corrections[index],
                         centerLongitude: centerLongitude)
            ))
        }

        let width = outputWidth
        let height = width / 2
        let rows = min(stripHeight, height)
        let sumLength = width * rows * MemoryLayout<SIMD4<Float>>.stride
        guard let colorSum = device.makeBuffer(length: sumLength,
                                               options: .storageModePrivate),
              let detailSum = device.makeBuffer(length: sumLength,
                                                options: .storageModePrivate),
              let output = device.makeBuffer(length: width * rows * 4,
                                             options: .storageModeShared) else {
            throw StitchError.metalUnavailable
        }

        var result = RGBAImage(width: width, height: height)
        for originY in stride(from: 0, to: height, by: rows) {
            try Task.checkCancellation()
            let count = min(rows, height - originY)
            guard let commands = queue.makeCommandBuffer(),
                  let blit = commands.makeBlitCommandEncoder() else {
                throw StitchError.metalUnavailable
            }
            blit.fill(buffer: colorSum, range: 0..<sumLength, value: 0)
            blit.fill(buffer: detailSum, range: 0..<sumLength, value: 0)
            blit.endEncoding()

            guard let encoder = commands.makeComputeCommandEncoder() else {
                throw StitchError.metalUnavailable
            }
            var strip = StripUniforms(
                outputWidth: UInt32(width),
                outputHeight: UInt32(height),
                originY: UInt32(originY)
            )
            let grid = MTLSize(width: width, height: count, depth: 1)
            encoder.setBytes(&strip,
                             length: MemoryLayout<StripUniforms>.stride,
                             index: 1)
            encoder.setBuffer(colorSum, offset: 0, index: 2)
            encoder.setBuffer(detailSum, offset: 0, index: 3)
            encoder.setBuffer(output, offset: 0, index: 4)

            encoder.setComputePipelineState(accumulatePipeline)
            for (textures, uniforms) in photos {
                var uniforms = uniforms
                encoder.setTextures(textures, range: 0..<textures.count)
                encoder.setBytes(&uniforms,
                                 length: MemoryLayout<ShotUniforms>.stride,
                                 index: 0)
                dispatch(grid, with: accumulatePipeline, on: encoder)
                encoder.memoryBarrier(scope: .buffers)
            }
            encoder.setComputePipelineState(resolvePipeline)
            dispatch(grid, with: resolvePipeline, on: encoder)
            encoder.endEncoding()

            commands.commit()
            await commands.completed()
            if let error = commands.error { throw error }

            let start = originY * width * 4
            let length = count * width * 4
            result.pixels.withUnsafeMutableBytes { bytes in
                bytes.baseAddress?.advanced(by: start).copyMemory(
                    from: output.contents(),
                    byteCount: length
                )
            }
            await progress(Double(originY + count) / Double(height))
        }
        // Pixels that no photo reached stay at alpha 0.
        return result
    }

    private func uniforms(
        for shot: CapturedShot,
        correction: PhotoCorrection,
        centerLongitude: Float
    ) -> ShotUniforms {
        // Turning the panorama about the vertical puts the center heading
        // in the middle column.
        let turn = simd_float3x3(simd_quatf(angle: -centerLongitude,
                                            axis: SIMD3(0, 1, 0)))
        let intrinsics = shot.intrinsics
        return ShotUniforms(
            cameraFromPanorama: shot.rotation.transpose * turn,
            intrinsics: SIMD4(
                intrinsics.focalLength.x, intrinsics.focalLength.y,
                intrinsics.principalPoint.x, intrinsics.principalPoint.y
            ),
            imageSize: intrinsics.imageSize,
            gain: SIMD4(correction.gain, 0),
            falloff2: SIMD4(correction.falloff2, 0),
            falloff4: SIMD4(correction.falloff4, 0)
        )
    }

    private func texture(
        for image: RGBAImage,
        device: MTLDevice
    ) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: image.width,
            height: image.height,
            mipmapped: false
        )
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw StitchError.metalUnavailable
        }
        image.pixels.withUnsafeBytes { bytes in
            if let base = bytes.baseAddress {
                texture.replace(
                    region: MTLRegionMake2D(0, 0, image.width, image.height),
                    mipmapLevel: 0,
                    withBytes: base,
                    bytesPerRow: image.width * 4
                )
            }
        }
        return texture
    }

    private func texture(
        for mask: SeamMask,
        device: MTLDevice
    ) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r8Unorm,
            width: mask.width,
            height: mask.height,
            mipmapped: false
        )
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw StitchError.metalUnavailable
        }
        mask.values.withUnsafeBytes { bytes in
            if let base = bytes.baseAddress {
                texture.replace(
                    region: MTLRegionMake2D(0, 0, mask.width, mask.height),
                    mipmapLevel: 0,
                    withBytes: base,
                    bytesPerRow: mask.width
                )
            }
        }
        return texture
    }

    private func dispatch(
        _ grid: MTLSize,
        with pipeline: MTLComputePipelineState,
        on encoder: MTLComputeCommandEncoder
    ) {
        let width = pipeline.threadExecutionWidth
        let height = pipeline.maxTotalThreadsPerThreadgroup / width
        encoder.dispatchThreads(
            grid,
            threadsPerThreadgroup: MTLSize(width: width, height: height,
                                           depth: 1)
        )
    }
}
