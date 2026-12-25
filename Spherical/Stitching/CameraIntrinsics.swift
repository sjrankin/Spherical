import simd

/// Pinhole model of the camera for one image, in that image's pixels.
nonisolated struct CameraIntrinsics: Sendable, Equatable {
    var focalLength: SIMD2<Float>
    var principalPoint: SIMD2<Float>
    var imageSize: SIMD2<Float>

    init(
        focalLength: SIMD2<Float>,
        principalPoint: SIMD2<Float>,
        imageSize: SIMD2<Float>
    ) {
        self.focalLength = focalLength
        self.principalPoint = principalPoint
        self.imageSize = imageSize
    }

    /// Creates intrinsics from ARKit's column-major camera matrix.
    init(matrix: simd_float3x3, imageSize: SIMD2<Float>) {
        focalLength = SIMD2(matrix.columns.0.x, matrix.columns.1.y)
        principalPoint = SIMD2(matrix.columns.2.x, matrix.columns.2.y)
        self.imageSize = imageSize
    }

    func scaled(toWidth width: Int, height: Int) -> CameraIntrinsics {
        let scale = SIMD2(Float(width), Float(height)) / imageSize
        return CameraIntrinsics(
            focalLength: focalLength * scale,
            principalPoint: principalPoint * scale,
            imageSize: SIMD2(Float(width), Float(height))
        )
    }

    /// Field of view across the screen of a portrait-held phone, which is
    /// the sensor's short side.
    var portraitHorizontalFieldOfView: Float {
        2 * atan(imageSize.y / (2 * focalLength.y))
    }

    var portraitVerticalFieldOfView: Float {
        2 * atan(imageSize.x / (2 * focalLength.x))
    }

    /// Squared distance from the principal point, about 1 at the corners.
    func radiusSquared(of pixel: SIMD2<Float>) -> Float {
        simd_length_squared(pixel - principalPoint)
            / simd_length_squared(imageSize / 2)
    }

    /// Projects a camera-space direction to a pixel, or returns `nil` when
    /// the direction falls outside the image.
    func pixel(for direction: SIMD3<Float>) -> SIMD2<Float>? {
        guard direction.z < 0 else { return nil }
        let pixel = SIMD2(
            principalPoint.x + focalLength.x * direction.x / -direction.z,
            principalPoint.y - focalLength.y * direction.y / -direction.z
        )
        guard pixel.x >= 0, pixel.y >= 0,
              pixel.x <= imageSize.x, pixel.y <= imageSize.y else {
            return nil
        }
        return pixel
    }

    /// The camera-space direction seen by a pixel.
    func direction(for pixel: SIMD2<Float>) -> SIMD3<Float> {
        simd_normalize(SIMD3(
            (pixel.x - principalPoint.x) / focalLength.x,
            -(pixel.y - principalPoint.y) / focalLength.y,
            -1
        ))
    }
}
