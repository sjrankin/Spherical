import CoreGraphics

/// Zoom and position of an image shown flat. A zoom of 1 fits the whole
/// image in the view.
nonisolated struct FlatCamera: Sendable, Equatable {
    static let zooms: ClosedRange<CGFloat> = 1...20

    private(set) var zoom: CGFloat = 1
    /// How far the image's center is from the view's center, in points.
    private(set) var offset = CGSize.zero

    /// Keeps the point at the center of the view where it is.
    mutating func zoom(by magnification: CGFloat) {
        guard magnification > 0 else { return }
        let newZoom = min(max(zoom * magnification, Self.zooms.lowerBound),
                          Self.zooms.upperBound)
        let change = newZoom / zoom
        zoom = newZoom
        offset.width *= change
        offset.height *= change
        if zoom == 1 { offset = .zero }
    }

    /// Moves the image, stopping when its edge reaches the view's edge.
    mutating func pan(
        by translation: CGSize,
        imageSize: CGSize,
        viewSize: CGSize
    ) {
        let moved = CGSize(width: offset.width + translation.width,
                           height: offset.height + translation.height)
        offset = clamped(moved, imageSize: imageSize, viewSize: viewSize)
    }

    /// The offset to draw with, which stays in bounds when the view is
    /// resized after panning.
    func offset(imageSize: CGSize, viewSize: CGSize) -> CGSize {
        clamped(offset, imageSize: imageSize, viewSize: viewSize)
    }

    private func clamped(
        _ offset: CGSize,
        imageSize: CGSize,
        viewSize: CGSize
    ) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let fit = min(viewSize.width / imageSize.width,
                      viewSize.height / imageSize.height)
        let reachX = max(0, imageSize.width * fit * zoom - viewSize.width) / 2
        let reachY = max(0, imageSize.height * fit * zoom - viewSize.height) / 2
        return CGSize(width: min(max(offset.width, -reachX), reachX),
                      height: min(max(offset.height, -reachY), reachY))
    }
}
