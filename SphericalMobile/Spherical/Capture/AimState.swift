/// How close the phone is to taking the next photo.
nonisolated struct AimState: Sendable, Equatable {
    /// Angle between the lens and the target, in radians.
    var error: Float = .pi
    /// Fraction of the required steady time that has passed.
    var progress: Float = 0
    var isTilted = false
    var shouldCapture = false
}
