import simd

/// One photo as the rotation refiner sees it.
nonisolated struct AlignmentView: Sendable {
    let image: GrayImage
    /// Intrinsics scaled to `image`.
    let intrinsics: CameraIntrinsics
    var rotation: simd_float3x3
}
