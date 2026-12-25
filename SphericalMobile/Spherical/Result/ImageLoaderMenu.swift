import PhotosUI
import SphericalCommon
import SwiftUI
import UniformTypeIdentifiers

/// Picks an image from Photos or Files and shows it on the sphere.
struct ImageLoaderMenu: View {
    @State private var isPickingPhoto = false
    @State private var isPickingFile = false
    @State private var photo: PhotosPickerItem?
    @State private var shown: SphereImage?
    @State private var isOpening = false
    @State private var errorMessage: String?

    var body: some View {
        Menu {
            Button("From Photos", systemImage: "photo.on.rectangle") {
                isPickingPhoto = true
            }
            Button("From Files", systemImage: "folder") {
                isPickingFile = true
            }
        } label: {
            if isOpening {
                ProgressView("Opening Image")
            } else {
                Label("View an Image", systemImage: "photo")
            }
        }
        .disabled(isOpening)
        .photosPicker(
            isPresented: $isPickingPhoto,
            selection: $photo,
            matching: .images,
            // The original file keeps transparency and metadata.
            preferredItemEncoding: .current
        )
        .fileImporter(
            isPresented: $isPickingFile,
            allowedContentTypes: [.image]
        ) { result in
            Task { await open(result) }
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task { await open(item) }
        }
        .fullScreenCover(item: $shown) { content in
            SphereView(content: content)
        }
        .alert(
            "Could Not Open Image",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func open(_ item: PhotosPickerItem) async {
        isOpening = true
        defer { isOpening = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self)
            else { throw StitchError.unreadablePhoto }
            shown = try await .decoding(data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func open(_ result: Result<URL, any Error>) async {
        isOpening = true
        defer { isOpening = false }
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer {
                if isScoped { url.stopAccessingSecurityScopedResource() }
            }
            shown = try await .reading(url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
