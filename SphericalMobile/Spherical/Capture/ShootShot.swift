import Foundation
import simd

/// How one photo is recorded in a shoot's manifest.
nonisolated struct ShootShot: Codable, Sendable {
    let file: String
    let targetID: Int
    let focalLength: SIMD2<Float>
    let principalPoint: SIMD2<Float>
    let imageSize: SIMD2<Float>
    /// Columns of the camera-to-world rotation.
    let rotation: [SIMD3<Float>]

    init(_ shot: CapturedShot) {
        file = shot.imageURL.lastPathComponent
        targetID = shot.targetID
        focalLength = shot.intrinsics.focalLength
        principalPoint = shot.intrinsics.principalPoint
        imageSize = shot.intrinsics.imageSize
        let matrix = shot.rotation
        rotation = [matrix.columns.0, matrix.columns.1, matrix.columns.2]
    }

    func capturedShot(in directory: URL) throws -> CapturedShot {
        guard rotation.count == 3 else { throw StitchError.unreadablePhoto }
        return CapturedShot(
            targetID: targetID,
            imageURL: directory.appending(path: file),
            intrinsics: CameraIntrinsics(
                focalLength: focalLength,
                principalPoint: principalPoint,
                imageSize: imageSize
            ),
            rotation: simd_float3x3(rotation[0], rotation[1], rotation[2])
        )
    }
}
