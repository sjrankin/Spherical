import SphericalCommon
import simd

/// Chooses which photo supplies each part of the panorama. Joins run where
/// neighboring photos agree, so that nearby things, which shift when the
/// phone moves, come whole from one photo.
nonisolated struct SeamFinder: Sendable {
    /// Canvas width; the height is half of this.
    var width = 1024
    /// Preference for using each photo near its center.
    private let centralityWeight: Float = 0.04
    /// Cost of any join, which keeps joins short.
    private let joinCost: Float = 0.02
    private let fixed: Float = 1e6

    /// One photo projected onto the canvas.
    private struct Projection {
        var colors: [SIMD3<Float>]
        /// Negative where the photo does not reach.
        var centrality: [Float]
    }

    /// - Parameters:
    ///   - views: Small copies of the photos.
    ///   - corrections: Brightness correction for each view.
    ///   - centerLongitude: World longitude at the canvas center.
    func masks(
        for views: [ExposureView],
        corrections: [PhotoCorrection],
        centerLongitude: Float
    ) throws -> [SeamMask] {
        let height = width / 2
        let count = width * height
        var labels = [Int](repeating: -1, count: count)
        var colors = [SIMD3<Float>](repeating: .zero, count: count)
        var centrality = [Float](repeating: -1, count: count)

        // Level photos hold most of what matters, so they are placed first.
        let order = views.indices.sorted {
            let first = abs(views[$0].rotation.cameraForward.latitude)
            let second = abs(views[$1].rotation.cameraForward.latitude)
            return (first * 8).rounded() < (second * 8).rounded()
        }
        for index in order {
            try Task.checkCancellation()
            let photo = project(views[index], correction: corrections[index],
                                centerLongitude: centerLongitude)
            let taken = join(photo, labels: labels, colors: colors,
                             centrality: centrality)
            for pixel in taken {
                labels[pixel] = index
                colors[pixel] = photo.colors[pixel]
                centrality[pixel] = photo.centrality[pixel]
            }
        }
        return views.indices.map { index in
            SeamMask(width: width, height: height,
                     values: labels.map { $0 == index ? 255 : 0 })
        }
    }

    private func project(
        _ view: ExposureView,
        correction: PhotoCorrection,
        centerLongitude: Float
    ) -> Projection {
        let height = width / 2
        var result = Projection(
            colors: [SIMD3<Float>](repeating: .zero, count: width * height),
            centrality: [Float](repeating: -1, count: width * height)
        )
        let intrinsics = view.intrinsics
        let toCamera = view.rotation.transpose
        let longitudes = (0..<width).map { x in
            (Float(x) + 0.5) / Float(width) * 2 * .pi - .pi + centerLongitude
        }
        let sines = longitudes.map { sin($0) }
        let cosines = longitudes.map { cos($0) }
        // Rows farther than this from the lens cannot be in the photo.
        let reach = simd_length(SIMD2(
            intrinsics.portraitHorizontalFieldOfView,
            intrinsics.portraitVerticalFieldOfView
        )) / 2 + 0.1
        let forward = view.rotation.cameraForward.latitude
        for y in 0..<height {
            let latitude = .pi / 2 - (Float(y) + 0.5) / Float(height) * .pi
            guard abs(latitude - forward) <= reach else { continue }
            let level = cos(latitude)
            let rise = sin(latitude)
            for x in 0..<width {
                let direction = SIMD3(level * sines[x], rise,
                                      -level * cosines[x])
                guard let point = intrinsics
                    .pixel(for: toCamera * direction) else { continue }
                let edge = simd_min(point, intrinsics.imageSize - point)
                    / intrinsics.imageSize * 2
                let radius = intrinsics.radiusSquared(of: point)
                let exponent = correction.gain + correction.falloff2 * radius
                    + correction.falloff4 * radius * radius
                let shade = SIMD3(exp(-exponent.x), exp(-exponent.y),
                                  exp(-exponent.z))
                let pixel = y * width + x
                result.colors[pixel] = view.image.color(at: point) * shade
                result.centrality[pixel] = max(edge.x * edge.y, 0)
            }
        }
        return result
    }

    /// The canvas pixels the new photo should supply: everything no earlier
    /// photo reaches, plus its side of the best join through the overlap.
    private func join(
        _ photo: Projection,
        labels: [Int],
        colors: [SIMD3<Float>],
        centrality: [Float]
    ) -> [Int] {
        let height = width / 2
        var taken: [Int] = []
        var overlap: [Int] = []
        var node = [Int32](repeating: -1, count: labels.count)
        for pixel in labels.indices where photo.centrality[pixel] >= 0 {
            if labels[pixel] < 0 {
                taken.append(pixel)
            } else {
                node[pixel] = Int32(overlap.count)
                overlap.append(pixel)
            }
        }
        guard !overlap.isEmpty else { return taken }

        // Left, right, up, down; the sphere wraps from side to side.
        func neighbors(of pixel: Int) -> [Int?] {
            let x = pixel % width
            let y = pixel / width
            return [
                y * width + (x + width - 1) % width,
                y * width + (x + 1) % width,
                y > 0 ? pixel - width : nil,
                y < height - 1 ? pixel + width : nil,
            ]
        }
        var links = [Int32](repeating: -1, count: overlap.count * 4)
        for (index, pixel) in overlap.enumerated() {
            for (direction, other) in neighbors(of: pixel).enumerated() {
                if let other { links[index * 4 + direction] = node[other] }
            }
        }

        func disagreement(_ pixel: Int) -> Float {
            simd_reduce_add(simd_abs(colors[pixel] - photo.colors[pixel]))
        }
        var graph = GraphCut(neighbors: links)
        for (index, pixel) in overlap.enumerated() {
            var bordersOld = false
            var bordersNew = false
            for (direction, other) in neighbors(of: pixel).enumerated() {
                guard let other else { continue }
                if node[other] >= 0 {
                    let cost = disagreement(pixel) + disagreement(other)
                    graph.setCapacity(cost + joinCost, from: index,
                                      direction: direction)
                } else if photo.centrality[other] >= 0 {
                    bordersNew = true
                } else if labels[other] >= 0 {
                    bordersOld = true
                }
            }
            // The source keeps the earlier photo; the sink takes the new.
            var tie = centralityWeight
                * (centrality[pixel] - photo.centrality[pixel])
            if bordersOld { tie += fixed }
            if bordersNew { tie -= fixed }
            graph.setTerminal(tie, for: index)
        }
        graph.solve()
        for (index, pixel) in overlap.enumerated()
        where !graph.isOnSourceSide(index) {
            taken.append(pixel)
        }
        return taken
    }
}
