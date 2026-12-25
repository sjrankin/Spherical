import CoreGraphics
import Testing
@testable import SphericalCommon

struct SphereControllerTests {
    @Test func resetKeepsTheViewpoint() {
        let controller = SphereController()
        controller.camera.viewpoint = .inside
        controller.turn(by: CGSize(width: 50, height: 20))
        controller.reset()
        #expect(controller.camera.viewpoint == .inside)
        #expect(controller.camera.longitude == 0)
        #expect(controller.camera.latitude == 0)
    }
}
