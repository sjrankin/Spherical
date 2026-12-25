import Foundation
import SphericalCommon
import simd

/// The set of photo directions that covers the whole sphere: a ring at the
/// horizon, a ring above and below it, and one shot at each pole.
nonisolated struct CapturePlan: Sendable {
    let targets: [CaptureTarget]

    /// The order to take the photos in when beginning with a given target.
    /// The level, high, and low photos are each taken together, beginning
    /// with the given target's group. A group goes around its ring from the
    /// heading of that target and includes its pole.
    func order(startingAt startID: Int) -> [CaptureTarget] {
        guard let start = targets.first(where: { $0.id == startID }) else {
            return targets
        }
        func group(_ target: CaptureTarget) -> Int {
            target.pitch == 0 ? 0 : target.pitch > 0 ? 1 : 2
        }
        func separation(_ target: CaptureTarget) -> Float {
            abs(atan2(sin(target.yaw - start.yaw),
                      cos(target.yaw - start.yaw)))
        }
        let groups = [group(start)] + [0, 1, 2].filter { $0 != group(start) }
        return groups.flatMap { wanted -> [CaptureTarget] in
            let members = targets.filter { group($0) == wanted }
            let ring = members.filter { !$0.isPole }
            let pole = members.filter(\.isPole)
            let first = ring.indices.min {
                separation(ring[$0]) < separation(ring[$1])
            } ?? 0
            let around = Array(ring[first...] + ring[..<first])
            return start.isPole && wanted == group(start)
                ? pole + around : around + pole
        }
    }

    /// - Parameters:
    ///   - horizontalFieldOfView: Portrait horizontal field of view.
    ///   - verticalFieldOfView: Portrait vertical field of view.
    ///   - overlap: Fraction of each photo shared with its neighbor.
    init(
        horizontalFieldOfView: Float,
        verticalFieldOfView: Float,
        overlap: Float = 0.3
    ) {
        let ringPitch = Float(45).degreesAsRadians
        let step = horizontalFieldOfView * (1 - overlap)
        var targets: [CaptureTarget] = []

        func addRing(pitch: Float) {
            // Size the ring for its edge nearest the horizon, where the
            // circle to be covered is widest.
            let innerEdge = max(0, abs(pitch) - verticalFieldOfView / 3)
            let count = max(3, Int((2 * .pi * cos(innerEdge) / step)
                .rounded(.up)))
            for index in 0..<count {
                let yaw = Float(index) / Float(count) * 2 * .pi
                targets.append(CaptureTarget(
                    id: targets.count,
                    yaw: yaw,
                    pitch: pitch
                ))
            }
        }

        func addPole(pitch: Float) {
            targets.append(CaptureTarget(
                id: targets.count,
                yaw: 0,
                pitch: pitch
            ))
        }

        // Each pole is taken right after the ring nearest to it.
        addRing(pitch: 0)
        addRing(pitch: ringPitch)
        addPole(pitch: .pi / 2)
        addRing(pitch: -ringPitch)
        addPole(pitch: -.pi / 2)
        self.targets = targets
    }
}
