/// Brightness correction for one photo. A pixel at squared radius `r` is
/// multiplied by `exp(-(gain + falloff2 * r + falloff4 * r * r))`, per
/// color channel.
nonisolated struct PhotoCorrection: Sendable, Equatable {
    var gain = SIMD3<Float>.zero
    var falloff2 = SIMD3<Float>.zero
    var falloff4 = SIMD3<Float>.zero
}
