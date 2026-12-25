import CoreGraphics
import Observation

/// The camera of a sphere view and the glide left over from a flick.
@Observable
@MainActor
public final class SphereController {
    public var camera = SphereCamera()

    private var glide: Task<Void, Never>?

    public init() {}

    public func turn(by translation: CGSize) {
        camera.turn(by: translation)
    }

    public func zoom(by magnification: CGFloat) {
        stopGliding()
        camera.zoom(by: magnification)
    }

    /// Faces the front at the starting zoom, keeping the viewpoint.
    public func reset() {
        stopGliding()
        let viewpoint = camera.viewpoint
        camera = SphereCamera()
        camera.viewpoint = viewpoint
    }

    public func startGliding(velocity: CGSize) {
        stopGliding()
        glide = Task {
            var momentum = Momentum(velocity: velocity)
            let clock = ContinuousClock()
            var previous = clock.now
            while momentum.isMoving {
                do {
                    try await Task.sleep(for: .milliseconds(8))
                } catch {
                    return
                }
                let now = clock.now
                turn(by: momentum.advance(
                    by: (now - previous) / .seconds(1)
                ))
                previous = now
            }
        }
    }

    public func stopGliding() {
        glide?.cancel()
        glide = nil
    }
}
