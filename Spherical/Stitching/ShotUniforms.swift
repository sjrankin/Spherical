import simd

/// Per-photo values for the Metal kernel. The layout matches the shader.
nonisolated struct ShotUniforms {
    var cameraFromPanorama: simd_float3x3
    var intrinsics: SIMD4<Float>
    var imageSize: SIMD2<Float>
    /// Brightness correction; the fourth component is unused.
    var gain: SIMD4<Float>
    var falloff2: SIMD4<Float>
    var falloff4: SIMD4<Float>
}
