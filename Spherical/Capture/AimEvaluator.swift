import Foundation
import SphericalCommon
import simd

/// Decides when the phone is pointed at a target and held still enough to
/// take the photo automatically.
nonisolated struct AimEvaluator: Sendable {
    var aimTolerance = Float(4).degreesAsRadians
    var rollTolerance = Float(15).degreesAsRadians
    /// Radians per second.
    var steadySpeed = Float(6).degreesAsRadians
    var holdDuration: TimeInterval = 0.4

    private var previousForward: SIMD3<Float>?
    private var previousTime: TimeInterval = 0
    private var holdStart: TimeInterval?

    mutating func reset() {
        previousForward = nil
        holdStart = nil
    }

    mutating func update(
        rotation: simd_float3x3,
        target: SIMD3<Float>,
        isPole: Bool,
        time: TimeInterval
    ) -> AimState {
        let forward = rotation.cameraForward
        var state = AimState(error: forward.angle(to: target))
        // Roll has no meaning when the lens points straight up or down.
        state.isTilted = !isPole && abs(rotation.portraitRoll) > rollTolerance

        var isSteady = false
        if let previousForward, time > previousTime {
            let speed = forward.angle(to: previousForward)
                / Float(time - previousTime)
            isSteady = speed < steadySpeed
        }
        previousForward = forward
        previousTime = time

        guard state.error < aimTolerance, isSteady, !state.isTilted else {
            holdStart = nil
            return state
        }
        let start = holdStart ?? time
        holdStart = start
        state.progress = Float(min(1, (time - start) / holdDuration))
        state.shouldCapture = state.progress >= 1
        return state
    }
}
