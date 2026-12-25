import SwiftUI

/// The aiming circle: white with a thin black edge inside and out, so that
/// it shows against bright and dark scenes alike.
struct ReticleView: View {
    private let lineWidth: CGFloat = 4
    private let borderWidth: CGFloat = 1

    var body: some View {
        ZStack {
            // A wider black ring behind the white one forms both borders.
            Circle()
                .stroke(.black, lineWidth: lineWidth + 2 * borderWidth)
            Circle()
                .stroke(.white, lineWidth: lineWidth)
        }
    }
}
