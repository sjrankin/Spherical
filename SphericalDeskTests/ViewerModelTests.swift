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
}
