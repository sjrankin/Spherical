import CoreGraphics
import simd
import Testing
@testable import SphericalCommon

struct SphereCameraTests {
    /// A camera turned away from the start.
    private var turned: SphereCamera {
        var camera = SphereCamera()
        camera.turn(by: CGSize(width: -90, height: 40))
        return camera
    }

    @Test func imageFollowsTheFinger() {
        var camera = SphereCamera()
        camera.turn(by: CGSize(width: 40, height: 40))
        // Dragging right and down brings what was left and above to center.
        #expect(camera.longitude < 0)
        #expect(camera.latitude > 0)
    }

    @Test func insideCameraLooksAtTheCurrentPoint() {
        let camera = turned
        let wanted = SIMD3<Float>.direction(
            longitude: camera.longitude, latitude: camera.latitude
        )
        let forward = camera.lookOrientation.act(SIMD3(0, 0, -1))
        #expect(forward.angle(to: wanted) < 1e-3)
        // Not mirrored: the camera's right is toward greater longitude.
        let right = camera.lookOrientation.act(SIMD3(1, 0, 0))
        let east = SIMD3(cos(camera.longitude), 0, sin(camera.longitude))
        #expect(right.angle(to: east) < 1e-3)
    }

    @Test func outsideSphereShowsTheCurrentPoint() {
        let camera = turned
        let point = SIMD3<Float>(
            cos(camera.latitude) * sin(camera.longitude),
            sin(camera.latitude),
            cos(camera.latitude) * cos(camera.longitude)
        )
        let facing = camera.globeOrientation.act(point)
        #expect(facing.angle(to: SIMD3(0, 0, 1)) < 1e-3)
    }

    @Test func switchingKeepsThePointInView() {
        var camera = turned
        let before = (camera.longitude, camera.latitude)
        camera.viewpoint = .inside
        #expect((camera.longitude, camera.latitude) == before)
    }

    @Test func tiltStopsAtThePoles() {
        var camera = SphereCamera()
        camera.turn(by: CGSize(width: 0, height: 10_000))
        #expect(camera.latitude == .pi / 2)
    }

    @Test(arguments: SphereViewpoint.allCases)
    func zoomStaysInRange(viewpoint: SphereViewpoint) {
        var camera = SphereCamera()
        camera.viewpoint = viewpoint
        func level() -> Float {
            viewpoint == .outside ? camera.distance : camera.fieldOfView
        }
        let range = viewpoint == .outside
            ? SphereCamera.distances : SphereCamera.fieldsOfView
        camera.zoom(by: 100)
        #expect(level() == range.lowerBound)
        camera.zoom(by: 0.001)
        #expect(level() == range.upperBound)
    }
}
