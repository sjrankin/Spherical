import CoreVideo
import Foundation
import simd

/// Keeps the photos of one shoot in their own folder. Shoots are kept in
/// Documents, visible in the Files app, so they can be stitched again.
nonisolated struct ShotStore: Sendable {
    /// Width of the stored photos, in pixels.
    static let photoWidth = 1600

    let directory: URL

    /// A store for a shoot beginning now.
    static func newShoot(at date: Date = .now) -> ShotStore {
        let name = date.formatted(Date.VerbatimFormatStyle(
            format: """
            \(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\
            .\(minute: .twoDigits).\(second: .twoDigits)
            """,
            timeZone: .current,
            calendar: Calendar(identifier: .gregorian)
        ))
        return ShotStore(directory: .documentsDirectory
            .appending(path: "Shoots")
            .appending(path: name))
    }

    @concurrent
    func save(
        _ pixelBuffer: sending CVPixelBuffer,
        targetID: Int,
        intrinsics: CameraIntrinsics,
        rotation: simd_float3x3
    ) async throws -> CapturedShot {
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let url = directory.appending(path: "\(UUID().uuidString).jpg")
        let size = try pixelBuffer.writeJPEG(to: url, width: Self.photoWidth)
        return CapturedShot(
            targetID: targetID,
            imageURL: url,
            intrinsics: intrinsics.scaled(toWidth: size.width,
                                          height: size.height),
            rotation: rotation
        )
    }
}
