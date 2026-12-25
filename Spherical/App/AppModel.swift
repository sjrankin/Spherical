import Observation
import Photos

@MainActor
@Observable
final class AppModel {
    private(set) var phase = AppPhase.capturing
    private(set) var isSaving = false
    private(set) var isSaved = false
    var errorMessage: String?

    let capture = CaptureSession()
    private var buildTask: Task<Void, Never>?

    func stitch() {
        let shots = capture.shots
        guard !shots.isEmpty, !capture.isCapturing else { return }
        let center = capture.centerLongitude
        phase = .stitching(progress: 0)
        isSaved = false
        errorMessage = nil
        buildTask = Task {
            do {
                let result = try await PanoramaBuilder().build(
                    from: shots,
                    centerLongitude: center
                ) { fraction in
                    await self.report(fraction)
                }
                try Task.checkCancellation()
                phase = .finished(result)
            } catch is CancellationError {
                phase = .capturing
            } catch {
                errorMessage = error.localizedDescription
                phase = .capturing
            }
        }
    }

    func cancelStitching() {
        buildTask?.cancel()
    }

    func save(_ result: PanoramaResult) async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await PHPhotoLibrary.savePanorama(
                at: result.fileURL,
                cropped: result.croppedFileURL
            )
            isSaved = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startNewPanorama() {
        capture.reset()
        phase = .capturing
    }

    /// Returns from the result to add or retake photos.
    func backToCapture() {
        phase = .capturing
    }

    private func report(_ fraction: Double) {
        if case .stitching = phase {
            phase = .stitching(progress: fraction)
        }
    }
}
