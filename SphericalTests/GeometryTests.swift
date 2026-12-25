import SphericalCommon
import simd
import Testing
@testable import Spherical

struct GeometryTests {
    @Test func directionRoundTrips() {
        let direction = SIMD3<Float>.direction(longitude: 1, latitude: -0.5)
        #expect(abs(direction.longitude - 1) < 1e-5)
        #expect(abs(direction.latitude + 0.5) < 1e-5)
    }

    @Test func portraitCameraLooksWhereAsked() {
        let camera = simd_float3x3.portraitCamera(
            longitude: 2, latitude: 0.6, roll: 0.2
        )
        let wanted = SIMD3<Float>.direction(longitude: 2, latitude: 0.6)
        #expect(camera.cameraForward.angle(to: wanted) < 1e-3)
        #expect(abs(camera.determinant - 1) < 1e-4)
    }

    @Test func rollIsMeasured() {
        let camera = simd_float3x3.portraitCamera(
            longitude: 1, latitude: 0, roll: 0.3
        )
        #expect(abs(camera.portraitRoll - 0.3) < 1e-4)
    }

    @Test func pixelProjectionRoundTrips() throws {
        let intrinsics = SyntheticSphere().intrinsics
        let pixel = SIMD2<Float>(37, 251)
        let result = try #require(
            intrinsics.pixel(for: intrinsics.direction(for: pixel))
        )
        #expect(simd_distance(result, pixel) < 1e-2)
    }

    @Test func directionsBehindTheCameraAreNotSeen() {
        let intrinsics = SyntheticSphere().intrinsics
        #expect(intrinsics.pixel(for: SIMD3(0, 0, 1)) == nil)
    }
}
