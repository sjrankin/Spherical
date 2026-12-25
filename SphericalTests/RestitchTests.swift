import Foundation
import Testing
@testable import Spherical

/// Stitches a shoot copied from the phone. Run it with the folder in the
/// environment variable `TEST_RUNNER_SHOOT_DIR`; see the README.
struct RestitchTests {
    private nonisolated static var folder: String? {
        ProcessInfo.processInfo.environment["SHOOT_DIR"]
    }

    @Test(.enabled(if: folder != nil))
    func restitchSavedShoot() async throws {
        let path = try #require(Self.folder)
        let directory = URL(filePath: path, directoryHint: .isDirectory)
        let shoot = try Shoot(contentsOf: directory)
        let result = try await PanoramaBuilder().build(
            from: try shoot.capturedShots(in: directory),
            centerLongitude: shoot.centerLongitude
        ) { _ in }
        let output = directory.appending(
            path: "restitched.\(result.fileURL.pathExtension)"
        )
        try? FileManager.default.removeItem(at: output)
        try FileManager.default.copyItem(at: result.fileURL, to: output)
    }
}
