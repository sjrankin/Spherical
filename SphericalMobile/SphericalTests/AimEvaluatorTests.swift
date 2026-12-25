import SphericalCommon
import simd
import Testing
@testable import Spherical

struct AimEvaluatorTests {
    private let target = SIMD3<Float>.direction(longitude: 0, latitude: 0)

    private func run(
        _ evaluator: inout AimEvaluator,
        frames: Int,
        rotation: (Int) -> simd_float3x3
    ) -> AimState {
        var state = AimState()
        for frame in 0..<frames {
            state = evaluator.update(
                rotation: rotation(frame),
                target: target,
                isPole: false,
                time: Double(frame) / 30
            )
        }
        return state
    }

    @Test func capturesAfterHoldingStill() {
        var evaluator = AimEvaluator()
        let steady = simd_float3x3.portraitCamera(longitude: 0, latitude: 0)
        #expect(!run(&evaluator, frames: 5) { _ in steady }.shouldCapture)
        evaluator.reset()
        #expect(run(&evaluator, frames: 20) { _ in steady }.shouldCapture)
    }

    @Test func doesNotCaptureWhileMoving() {
        var evaluator = AimEvaluator()
        let state = run(&evaluator, frames: 30) { frame in
            .portraitCamera(
                longitude: frame.isMultiple(of: 2) ? 0.02 : -0.02,
                latitude: 0
            )
        }
        #expect(!state.shouldCapture)
    }

    @Test func doesNotCaptureWhenTilted() {
        var evaluator = AimEvaluator()
        let state = run(&evaluator, frames: 30) { _ in
            .portraitCamera(longitude: 0, latitude: 0, roll: 0.5)
        }
        #expect(state.isTilted)
        #expect(!state.shouldCapture)
    }

    @Test func doesNotCaptureOffTarget() {
        var evaluator = AimEvaluator()
        let state = run(&evaluator, frames: 30) { _ in
            .portraitCamera(longitude: 0.3, latitude: 0)
        }
        #expect(!state.shouldCapture)
    }
}
