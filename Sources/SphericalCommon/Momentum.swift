import Foundation

/// The glide left over from a flick, which slows until it stops.
public nonisolated struct Momentum: Sendable, Equatable {
    /// How quickly the speed dies away, per second.
    public static let decay = 2.5
    /// Points per second below which the movement is over.
    public static let slowestSpeed = 10.0

    /// Points per second.
    public private(set) var velocity: CGSize

    public var isMoving: Bool {
        hypot(velocity.width, velocity.height) >= Self.slowestSpeed
    }

    public init(velocity: CGSize) {
        self.velocity = velocity
    }

    /// Advances time and returns how far to move, in points. The result is
    /// the same however the time is divided into steps.
    public mutating func advance(by seconds: Double) -> CGSize {
        let remaining = exp(-Self.decay * seconds)
        let reach = (1 - remaining) / Self.decay
        let movement = CGSize(width: velocity.width * reach,
                              height: velocity.height * reach)
        velocity = CGSize(width: velocity.width * remaining,
                          height: velocity.height * remaining)
        return movement
    }
}
