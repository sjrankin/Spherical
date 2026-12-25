import Foundation

/// Runs the steps from captured photos to a finished panorama file.
nonisolated struct PanoramaBuilder: Sendable {
    var refiner = RotationRefiner()
    var stitcher = PanoramaStitcher()

    @concurrent
    func build(
        from shots: [CapturedShot],
        centerLongitude: Float,
        progress: @Sendable (Double) async -> Void
    ) async throws -> PanoramaResult {
        await progress(0)
        let aligned = try await refiner.refine(shots)
        await progress(0.4)
        let panorama = try await stitcher.stitch(
            aligned,
            centerLongitude: centerLongitude
        ) { fraction in
            await progress(0.4 + fraction * 0.5)
        }
        try Task.checkCancellation()
        let url = try panorama.writePanorama(in: .temporaryDirectory)
        let croppedURL = try panorama.writeCroppedPanorama(
            in: .temporaryDirectory
        )
        let preview = try panorama.resized(width: 4096, height: 2048)
        await progress(1)
        return PanoramaResult(
            fileURL: url,
            croppedFileURL: croppedURL,
            preview: try preview.makeCGImage()
        )
    }
}
