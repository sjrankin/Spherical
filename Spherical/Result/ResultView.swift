import SphericalCommon
import SwiftUI

struct ResultView: View {
    let model: AppModel
    let result: PanoramaResult

    @State private var isShowingSphere = false

    var body: some View {
        VStack {
            ScrollView(.horizontal) {
                Image(decorative: result.preview, scale: 1)
                    .resizable()
                    .scaledToFit()
            }
            .defaultScrollAnchor(.center)

            Button("View on Sphere", systemImage: "globe") {
                isShowingSphere = true
            }
            .buttonStyle(.bordered)

            Button(
                model.isSaved ? "Saved to Photos" : "Save to Photos",
                systemImage: model.isSaved
                    ? "checkmark" : "square.and.arrow.down"
            ) {
                Task { await model.save(result) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isSaving || model.isSaved)

            HStack {
                Button("Back to Camera", systemImage: "camera",
                       action: model.backToCapture)
                Button("New Panorama", systemImage: "plus",
                       action: model.startNewPanorama)
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .fullScreenCover(isPresented: $isShowingSphere) {
            SphereView(
                content: SphereImage(panorama: result.preview)
            )
        }
    }
}
