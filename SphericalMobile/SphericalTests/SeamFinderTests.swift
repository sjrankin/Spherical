import SphericalCommon
import simd
import Testing
@testable import Spherical

struct SeamFinderTests {
    /// Something only one of two photos shows, as when a nearby object has
    /// shifted, must not be cut in two by the join.
    @Test func joinGoesAroundWhatDiffers() throws {
        let intrinsics = SyntheticSphere().intrinsics
        let gray = [UInt8](repeating: 128, count: 400 * 300 * 4)
        let turn: Float = 0.5
        var second = RGBAImage(width: 400, height: 300, pixels: gray)
        // A block in the middle of the overlap, seen in the second photo.
        let middle = SIMD3<Float>.direction(longitude: turn / 2, latitude: 0)
        let rotations = [0, turn].map {
            simd_float3x3.portraitCamera(longitude: $0, latitude: 0)
        }
        for y in 0..<300 {
            for x in 0..<400 {
                let ray = rotations[1] * intrinsics.direction(
                    for: SIMD2(Float(x), Float(y))
                )
                if ray.angle(to: middle) < 0.1 {
                    second[x, y] = SIMD4(255, 0, 0, 255)
                }
            }
        }
        let views = zip(
            [RGBAImage(width: 400, height: 300, pixels: gray), second],
            rotations
        ).map {
            ExposureView(image: $0, intrinsics: intrinsics, rotation: $1)
        }
        let finder = SeamFinder()

        let masks = try finder.masks(
            for: views,
            corrections: [PhotoCorrection(), PhotoCorrection()],
            centerLongitude: 0
        )

        var users: Set<Int> = []
        for y in 0..<finder.width / 2 {
            let latitude = .pi / 2
                - (Float(y) + 0.5) / Float(finder.width / 2) * .pi
            for x in 0..<finder.width {
                let longitude = (Float(x) + 0.5) / Float(finder.width)
                    * 2 * .pi - .pi
                let direction = SIMD3<Float>.direction(
                    longitude: longitude, latitude: latitude
                )
                guard direction.angle(to: middle) < 0.1 else { continue }
                for index in 0..<2 where masks[index]
                    .values[y * finder.width + x] > 0 {
                    users.insert(index)
                }
            }
        }
        #expect(users.count == 1)
    }
}
