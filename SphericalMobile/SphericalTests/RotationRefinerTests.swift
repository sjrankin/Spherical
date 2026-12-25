import SphericalCommon
import simd
import Testing
@testable import Spherical

struct RotationRefinerTests {
    @Test func correctsTrackingError() throws {
        var sphere = SyntheticSphere()
        sphere.detail = 0.15
        let truth = [0, 0.5].map { longitude in
            simd_float3x3.portraitCamera(longitude: longitude, latitude: 0)
        }
        var views = truth.map { rotation in
            AlignmentView(
                image: GrayImage(sphere.photo(rotation: rotation)),
                intrinsics: sphere.intrinsics,
                rotation: rotation
            )
        }
        let error = simd_float3x3(simd_quatf(
            angle: Float(1.5).degreesAsRadians,
            axis: simd_normalize(SIMD3(1, 1, 0.5))
        ))
        views[1].rotation = error * views[1].rotation

        let refined = try RotationRefiner().refinedRotations(for: views)

        #expect(refined[0] == truth[0])
        let remaining = abs(simd_quatf(
            refined[1] * truth[1].transpose
        ).angle)
        #expect(remaining.radiansAsDegrees < 0.3)
    }

    /// A blank wall or ceiling offers nothing to line up, only the uneven
    /// brightness of each photo, so the tracked pose must be kept.
    @Test func leavesFeaturelessPhotosAlone() throws {
        let intrinsics = SyntheticSphere().intrinsics
        var generator = SystemRandomNumberGenerator()
        let truth = [0, 0.5].map { longitude in
            simd_float3x3.portraitCamera(longitude: longitude, latitude: 0)
        }
        let views = truth.map { rotation in
            let width = Int(intrinsics.imageSize.x)
            let height = Int(intrinsics.imageSize.y)
            let values = (0..<width * height).map { index in
                let offset = SIMD2(Float(index % width), Float(index / width))
                    - intrinsics.principalPoint
                let radius = simd_length_squared(offset)
                    / simd_length_squared(intrinsics.imageSize / 2)
                let noise = Float.random(in: -0.02...0.02, using: &generator)
                return 0.6 * (1 - 0.3 * radius) + noise
            }
            return AlignmentView(
                image: GrayImage(width: width, height: height, values: values),
                intrinsics: intrinsics,
                rotation: rotation
            )
        }

        let refined = try RotationRefiner().refinedRotations(for: views)

        let moved = abs(simd_quatf(refined[1] * truth[1].transpose).angle)
        #expect(moved.radiansAsDegrees < 0.2)
    }
}
