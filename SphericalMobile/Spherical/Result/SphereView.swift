import SphericalCommon
import SwiftUI

/// An image on a sphere against black, with a wireframe showing where
/// nothing covers it, seen from outside or from its center. Drag to look
/// around, flick to keep it gliding, and pinch
/// to zoom. A touch stops the glide.
struct SphereView: View {
    let content: SphereImage

    @Environment(\.dismiss) private var dismiss
    @State private var controller = SphereController()
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            SphereSceneView(controller: controller, content: content) {
                errorMessage = $0.localizedDescription
            }
            .ignoresSafeArea()
            .overlay {
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.white)
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Viewpoint",
                           selection: $controller.camera.viewpoint) {
                        ForEach(SphereViewpoint.allCases, id: \.self) {
                            Text($0.title)
                        }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
