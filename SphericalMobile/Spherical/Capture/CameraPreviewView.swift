import ARKit
import SwiftUI

/// Shows the ARKit camera feed. SwiftUI has no view that displays an
/// existing `ARSession`, so this wraps `ARSCNView`.
struct CameraPreviewView: UIViewRepresentable {
    let session: ARSession

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView()
        view.session = session
        view.automaticallyUpdatesLighting = false
        return view
    }

    func updateUIView(_ view: ARSCNView, context: Context) {}
}
