import Foundation
import ImageIO
import SphericalCommon
import simd
import UniformTypeIdentifiers
@testable import Spherical

/// A made-up world with a known color in every direction, and a camera
/// that photographs it.
nonisolated struct SyntheticSphere {
    var intrinsics = CameraIntrinsics(
        focalLength: SIMD2(300, 300),
        principalPoint: SIMD2(200, 150),
        imageSize: SIMD2(400, 300)
    )

    /// Strength of a fine pattern, for tests that need texture.
    var detail: Float = 0

    func color(_ direction: SIMD3<Float>) -> SIMD3<Float> {
        let d = simd_normalize(direction)
        let fine = detail * sin(41 * d.x) * sin(37 * d.y + 1)
            * sin(43 * d.z + 2)
        return fine + SIMD3(
            0.5 + 0.35 * sin(7 * d.x + 3 * d.y) * cos(5 * d.z),
            0.5 + 0.35 * sin(6 * d.y - 4 * d.z) * cos(8 * d.x),
            0.5 + 0.35 * sin(5 * d.z + 6 * d.x) * cos(7 * d.y)
        )
    }

    /// - Parameters:
    ///   - gain: Exposure of this photo relative to the world.
    ///   - falloff: Darkening at the corners, as a fraction.
    func photo(
        rotation: simd_float3x3,
        gain: Float = 1,
        falloff: Float = 0
    ) -> RGBAImage {
        let width = Int(intrinsics.imageSize.x)
        let height = Int(intrinsics.imageSize.y)
        var image = RGBAImage(width: width, height: height)
        for y in 0..<height {
            for x in 0..<width {
                let ray = intrinsics.direction(
                    for: SIMD2(Float(x) + 0.5, Float(y) + 0.5)
                )
                let offset = SIMD2(Float(x) + 0.5, Float(y) + 0.5)
                    - intrinsics.principalPoint
                let radius = simd_length_squared(offset)
                    / simd_length_squared(intrinsics.imageSize / 2)
                let shade = gain * (1 - falloff * radius)
                let value = simd_clamp(color(rotation * ray) * shade,
                                       .zero, .one) * 255
                image[x, y] = SIMD4(SIMD3<UInt8>(
                    value.rounded(.toNearestOrEven)
                ), 255)
            }
        }
        return image
    }

    /// Writes a lossless photo and returns it as a captured shot.
    func shot(
        rotation: simd_float3x3,
        targetID: Int,
        in directory: URL,
        gain: Float = 1,
        falloff: Float = 0
    ) throws -> CapturedShot {
        let url = directory.appending(path: "\(targetID).png")
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else { throw StitchError.imageCreation }
        CGImageDestinationAddImage(
            destination,
            try photo(rotation: rotation, gain: gain, falloff: falloff)
                .makeCGImage(),
            nil
        )
        guard CGImageDestinationFinalize(destination) else {
            throw StitchError.imageCreation
        }
        return CapturedShot(
            targetID: targetID,
            imageURL: url,
            intrinsics: intrinsics,
            rotation: rotation
        )
    }

    var plan: CapturePlan {
        CapturePlan(
            horizontalFieldOfView: intrinsics.portraitHorizontalFieldOfView,
            verticalFieldOfView: intrinsics.portraitVerticalFieldOfView
        )
    }
}

nonisolated func temporaryTestDirectory() throws -> URL {
    let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(
        at: url,
        withIntermediateDirectories: true
    )
    return url
}
