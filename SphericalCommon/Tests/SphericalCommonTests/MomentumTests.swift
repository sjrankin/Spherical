import CoreGraphics
import Testing
@testable import SphericalCommon

struct MomentumTests {
    @Test func flickSlowsToAStop() {
        var momentum = Momentum(velocity: CGSize(width: 1000, height: -500))
        var previous = CGFloat.infinity
        var steps = 0
        while momentum.isMoving, steps < 1000 {
            let movement = momentum.advance(by: 1 / 60)
            #expect(movement.width > 0)
            #expect(movement.height < 0)
            #expect(movement.width < previous)
            previous = movement.width
            steps += 1
        }
        #expect(!momentum.isMoving)
        // A strong flick glides for one to three seconds.
        #expect((60...180).contains(steps))
    }

    @Test func distanceDoesNotDependOnFrameRate() {
        var fine = Momentum(velocity: CGSize(width: 800, height: 0))
        var coarse = fine
        let small = (0..<120).reduce(CGFloat.zero) { total, _ in
            total + fine.advance(by: 1 / 120).width
        }
        let large = coarse.advance(by: 1).width
        #expect(abs(small - large) < 1e-6)
    }

    @Test func slowReleaseDoesNotGlide() {
        #expect(!Momentum(velocity: CGSize(width: 5, height: 5)).isMoving)
    }
}
