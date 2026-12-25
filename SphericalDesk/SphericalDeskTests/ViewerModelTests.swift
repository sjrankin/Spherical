import CoreGraphics
import SphericalCommon
import Testing
@testable import SphericalDesk

struct ViewerModelTests {
    @Test func failureIsReported() async {
        let model = ViewerModel()
        let failure = SphereImageError.unreadable
        await model.load(named: "Broken") { throw failure }
        #expect(model.errorMessage == failure.errorDescription)
        #expect(model.image == nil)
        #expect(!model.isOpening)
    }

    @Test func zoomGoesToTheViewShowing() {
        let model = ViewerModel()
        let distance = model.sphere.camera.distance
        model.mode = .flat
        model.zoom(by: 2)
        #expect(model.flat.zoom == 2)
        #expect(model.sphere.camera.distance == distance)
        model.mode = .inside
        #expect(model.sphere.camera.viewpoint == .inside)
    }
}
