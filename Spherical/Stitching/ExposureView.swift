import simd

/// One photo as the exposure compensator sees it.
nonisolated struct ExposureView: Sendable {
    let image: RGBAImage
    /// Intrinsics scaled to `image`.
    let intrinsics: CameraIntrinsics
    let rotation: simd_float3x3
}
