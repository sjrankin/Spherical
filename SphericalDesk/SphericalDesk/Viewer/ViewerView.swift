import PhotosUI
import SphericalCommon
import SwiftUI

/// The window: an image on the sphere, or an invitation to open one.
struct ViewerView: View {
    @Bindable var model: ViewerModel

    @State private var photo: PhotosPickerItem?

    var body: some View {
        content
            .frame(minWidth: 480, minHeight: 360)
            .navigationTitle(model.name ?? "SphericalDesk")
            .toolbar {
                ViewerToolbar(model: model)
            }
            .overlay {
                if model.isOpening {
                    ProgressView("Opening Image")
                        .padding()
                        .background(.regularMaterial,
                                    in: .rect(cornerRadius: 8))
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                guard let url = urls.first else { return }
                Task { await model.open(url) }
            }
            // Open With, and files dropped on the Dock icon.
            .onOpenURL { url in
                Task { await model.open(url) }
            }
            .fileImporter(
                isPresented: $model.isPickingFile,
                allowedContentTypes: [.image]
            ) { result in
                switch result {
                case .success(let url):
                    Task { await model.open(url) }
                case .failure(let error):
                    model.errorMessage = error.localizedDescription
                }
            }
            .photosPicker(
                isPresented: $model.isPickingPhoto,
                selection: $photo,
                matching: .images,
                // The original file keeps transparency and metadata.
                preferredItemEncoding: .current
            )
            .onChange(of: photo) { _, item in
                guard let item else { return }
                photo = nil
                Task { await open(item) }
            }
            .alert(
                "Could Not Open Image",
                isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(model.errorMessage ?? "")
            }
    }

    @ViewBuilder
    private var content: some View {
        if let image = model.image {
            Group {
                if model.mode == .flat {
                    FlatImageView(model: model, content: image)
                } else {
                    SphereSceneView(controller: model.sphere,
                                    content: image) {
                        model.errorMessage = $0.localizedDescription
                    }
                }
            }
            .modifier(ScrollZoom(zoom: model.zoom))
            // A new image gets a new scene.
            .id(image.id)
        } else {
            ContentUnavailableView {
                Label("No Image", systemImage: "globe")
            } description: {
                Text("Drop an image here, or open one.")
            } actions: {
                Button("Open…") { model.isPickingFile = true }
                    .buttonStyle(.borderedProminent)
                Button("Open from Photos…") { model.isPickingPhoto = true }
            }
        }
    }

    private func open(_ item: PhotosPickerItem) async {
        await model.load(named: "Photo") {
            guard let data = try await item.loadTransferable(type: Data.self)
            else { throw SphereImageError.unreadable }
            return try await .decoding(
                data, maximumSide: ViewerModel.maximumImageSide
            )
        }
    }
}
