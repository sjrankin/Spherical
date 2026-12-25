import CoreGraphics
import Foundation
import Observation
import SphericalCommon

/// The image being shown and how it is being looked at.
@Observable
@MainActor
final class ViewerModel {
    /// How much one menu or button zoom changes the view.
    static let zoomStep: CGFloat = 1.25
    /// Keeps a full-size panorama from the iOS app sharp on a large screen.
    static let maximumImageSide = 8192

    private(set) var image: SphereImage?
    private(set) var name: String?
    private(set) var isOpening = false
    var sphere = SphereController()
    var flat = FlatCamera()
    var mode = ViewMode.outside {
        didSet {
            sphere.stopGliding()
            if let viewpoint = mode.viewpoint {
                sphere.camera.viewpoint = viewpoint
            }
        }
    }
    var isPickingFile = false
    var isPickingPhoto = false
    var errorMessage: String?

    private var latestRequest = 0

    func open(_ url: URL) async {
        await load(named: url.lastPathComponent) {
            let isScoped = url.startAccessingSecurityScopedResource()
            defer {
                if isScoped { url.stopAccessingSecurityScopedResource() }
            }
            return try await .reading(
                url, maximumSide: Self.maximumImageSide
            )
        }
    }

    /// Opens what `decode` produces. When several are asked for, the last
    /// one wins, however long each takes.
    func load(
        named name: String,
        _ decode: () async throws -> SphereImage
    ) async {
        latestRequest += 1
        let request = latestRequest
        isOpening = true
        do {
            let decoded = try await decode()
            guard request == latestRequest else { return }
            resetView()
            image = decoded
            self.name = name
        } catch {
            guard request == latestRequest else { return }
            errorMessage = error.localizedDescription
        }
        isOpening = false
    }

    /// Zooms whichever view is showing.
    func zoom(by magnification: CGFloat) {
        if mode == .flat {
            flat.zoom(by: magnification)
        } else {
            sphere.zoom(by: magnification)
        }
    }

    /// Returns the sphere and the flat image to how they started.
    func resetView() {
        sphere.reset()
        flat = FlatCamera()
    }
}
