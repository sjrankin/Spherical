import SphericalCommon
import SwiftUI

/// The image as it is, against black. Drag to move it, and pinch or scroll
/// to zoom.
struct FlatImageView: View {
    let model: ViewerModel
    let content: SphereImage

    @State private var viewSize = CGSize.zero
    @State private var lastDrag = CGSize.zero
    @State private var lastMagnification: CGFloat = 1

    private var imageSize: CGSize {
        CGSize(width: content.image.width, height: content.image.height)
    }

    var body: some View {
        // The black rectangle takes the size of the window, however large
        // the zoomed image becomes.
        Color.black
            .overlay {
                Image(decorative: content.image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(model.flat.zoom)
                    .offset(model.flat.offset(imageSize: imageSize,
                                              viewSize: viewSize))
            }
            .clipped()
            .contentShape(.rect)
            .onGeometryChange(for: CGSize.self, of: \.size) {
                viewSize = $0
            }
            .gesture(drag.simultaneously(with: magnify))
            .accessibilityLabel("Flat image")
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                model.flat.pan(
                    by: CGSize(
                        width: value.translation.width - lastDrag.width,
                        height: value.translation.height - lastDrag.height
                    ),
                    imageSize: imageSize,
                    viewSize: viewSize
                )
                lastDrag = value.translation
            }
            .onEnded { _ in lastDrag = .zero }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                model.zoom(by: value.magnification / lastMagnification)
                lastMagnification = value.magnification
            }
            .onEnded { _ in lastMagnification = 1 }
    }
}
