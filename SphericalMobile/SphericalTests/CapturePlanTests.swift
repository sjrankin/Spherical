import SphericalCommon
import simd
import Testing
@testable import Spherical

struct CapturePlanTests {
    /// Focal lengths, in pixels, of a 1920 × 1440 image. These span the
    /// wide cameras of current iPhones.
    @Test(arguments: [1300, 1450, 1600] as [Float])
    func everyDirectionIsPhotographed(focalLength: Float) {
        let intrinsics = CameraIntrinsics(
            focalLength: SIMD2(repeating: focalLength),
            principalPoint: SIMD2(960, 720),
            imageSize: SIMD2(1920, 1440)
        )
        let plan = CapturePlan(
            horizontalFieldOfView: intrinsics.portraitHorizontalFieldOfView,
            verticalFieldOfView: intrinsics.portraitVerticalFieldOfView
        )
        let cameras = plan.targets.map {
            simd_float3x3.portraitCamera(longitude: $0.yaw, latitude: $0.pitch)
        }
        var missed = 0
        let count = 5000
        for index in 0..<count {
            let y = 1 - 2 * (Float(index) + 0.5) / Float(count)
            let direction = SIMD3<Float>.direction(
                longitude: Float(index) * 2.399963,
                latitude: asin(y)
            )
            let isSeen = cameras.contains {
                intrinsics.pixel(for: $0.transpose * direction) != nil
            }
            if !isSeen { missed += 1 }
        }
        #expect(missed == 0)
        #expect(plan.targets.count < 45)
    }

    @Test func shootingCanBeginAtAnyDot() throws {
        let plan = SyntheticSphere().plan
        for start in plan.targets {
            let order = plan.order(startingAt: start.id)
            #expect(order.first == start)
            #expect(order.map(\.id).sorted() == plan.targets.map(\.id))
            // Level, high, and low photos each stay together.
            let groups = order.map { $0.pitch.sign == .minus ? -1
                : $0.pitch == 0 ? 0 : 1 }
            let changes = zip(groups, groups.dropFirst()).filter { $0 != $1 }
            #expect(changes.count == 2)
            #expect(groups.first == (start.pitch == 0 ? 0
                : start.pitch > 0 ? 1 : -1))
        }
    }

    @Test func polesAreTakenWithTheirRings() throws {
        let targets = SyntheticSphere().plan.targets
        let top = try #require(targets.firstIndex { $0.pitch > 1.5 })
        let bottom = try #require(targets.firstIndex { $0.pitch < -1.5 })
        #expect(targets[top - 1].pitch > 0)
        #expect(targets[top + 1].pitch < 0)
        #expect(bottom == targets.count - 1)
        #expect(targets[bottom - 1].pitch < 0)
    }

    @Test func targetsHaveUniqueIdentifiers() {
        let plan = SyntheticSphere().plan
        #expect(Set(plan.targets.map(\.id)).count == plan.targets.count)
        #expect(plan.targets.filter(\.isPole).count == 2)
    }
}
