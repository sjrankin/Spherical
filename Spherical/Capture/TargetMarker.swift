import CoreGraphics

/// Where a target appears over the camera preview.
nonisolated struct TargetMarker: Identifiable, Equatable {
    let id: Int
    let position: CGPoint
    let isNext: Bool
    let isDone: Bool
}
