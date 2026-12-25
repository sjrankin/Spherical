import Foundation
import simd

/// A photo on disk, with the camera pose it was taken from.
nonisolated struct CapturedShot: Identifiable, Sendable {
    let id = UUID()
    let targetID: Int
    let imageURL: URL
    let intrinsics: CameraIntrinsics
    /// Rotation from camera space to world space.
    var rotation: simd_float3x3
}
