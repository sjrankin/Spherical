import simd

/// Panorama directions use ARKit's gravity-aligned world: +y is up, and
/// longitude 0 looks down -z. Positive longitude turns to the right.
/// Angles are in radians.
extension SIMD3 where Scalar == Float {
    public nonisolated static func direction(
        longitude: Float,
        latitude: Float
    ) -> SIMD3<Float> {
        SIMD3<Float>(
            cos(latitude) * sin(longitude),
            sin(latitude),
            -cos(latitude) * cos(longitude)
        )
    }

    public nonisolated var longitude: Float {
        atan2(x, -z)
    }

    public nonisolated var latitude: Float {
        asin(simd_clamp(y / simd_length(self), -1, 1))
    }

    public nonisolated func angle(to other: SIMD3<Float>) -> Float {
        let cosine = simd_dot(simd_normalize(self), simd_normalize(other))
        return acos(simd_clamp(cosine, -1, 1))
    }
}

extension Float {
    public nonisolated var degreesAsRadians: Float {
        self * .pi / 180
    }

    public nonisolated var radiansAsDegrees: Float {
        self * 180 / .pi
    }
}
