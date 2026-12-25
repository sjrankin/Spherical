import SphericalCommon
import simd

/// Camera coordinates follow ARKit: +x right and +y up in the sensor's
/// landscape orientation, with the lens looking down -z. A phone held in
/// portrait therefore has its top edge toward the camera's -x axis.
extension simd_float3x3 {
    /// The rotation part of a camera transform.
    nonisolated init(rotationOf transform: simd_float4x4) {
        self.init(
            SIMD3(transform.columns.0.x, transform.columns.0.y,
                  transform.columns.0.z),
            SIMD3(transform.columns.1.x, transform.columns.1.y,
                  transform.columns.1.z),
            SIMD3(transform.columns.2.x, transform.columns.2.y,
                  transform.columns.2.z)
        )
    }

    /// An upright portrait camera looking in the given direction.
    nonisolated static func portraitCamera(
        longitude: Float,
        latitude: Float,
        roll: Float = 0
    ) -> simd_float3x3 {
        let forward = SIMD3<Float>.direction(
            longitude: longitude,
            latitude: latitude
        )
        let right = SIMD3<Float>(cos(longitude), 0, sin(longitude))
        let up = simd_cross(right, forward)
        let rolledUp = up * cos(roll) + right * sin(roll)
        let rolledRight = right * cos(roll) - up * sin(roll)
        return simd_float3x3(-rolledUp, rolledRight, -forward)
    }

    nonisolated var cameraForward: SIMD3<Float> {
        -columns.2
    }

    /// How far a portrait-held phone is tipped sideways, in radians.
    nonisolated var portraitRoll: Float {
        let deviceUp = -columns.0
        let deviceRight = columns.1
        return atan2(-deviceRight.y, deviceUp.y)
    }
}
