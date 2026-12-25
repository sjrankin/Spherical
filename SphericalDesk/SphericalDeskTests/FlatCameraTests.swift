import CoreGraphics
import Testing
@testable import SphericalDesk

struct FlatCameraTests {
    /// A 2:1 image in a square view fits as 400 by 200.
    private let imageSize = CGSize(width: 2000, height: 1000)
    private let viewSize = CGSize(width: 400, height: 400)

    private func pan(_ camera: inout FlatCamera, x: CGFloat, y: CGFloat) {
        camera.pan(by: CGSize(width: x, height: y),
                   imageSize: imageSize, viewSize: viewSize)
    }

    @Test func fittedImageDoesNotMove() {
        var camera = FlatCamera()
        pan(&camera, x: 100, y: 100)
        #expect(camera.offset == .zero)
    }

    @Test func panStopsAtTheImageEdges() {
        var camera = FlatCamera()
        camera.zoom(by: 4)
        // The image is now 1600 by 800.
        pan(&camera, x: 5000, y: -5000)
        #expect(camera.offset == CGSize(width: 600, height: -200))
    }

    @Test func zoomStaysInRangeAndRecenters() {
        var camera = FlatCamera()
        camera.zoom(by: 100)
        #expect(camera.zoom == FlatCamera.zooms.upperBound)
        pan(&camera, x: 300, y: 0)
        camera.zoom(by: 0.001)
        #expect(camera.zoom == 1)
        #expect(camera.offset == .zero)
    }
}
