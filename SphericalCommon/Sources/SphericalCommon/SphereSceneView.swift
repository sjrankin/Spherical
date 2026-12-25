import RealityKit
import SwiftUI

/// An image on a sphere against black, with a wireframe showing where
/// nothing covers it, seen from outside or from its center. Drag to look
/// around, flick to keep it gliding, and pinch or scroll to zoom. A click
/// stops the glide. Give it a new identity to show a different image.
public struct SphereSceneView: View {
    private let controller: SphereController
    private let content: SphereImage
    private let onFailure: (any Error) -> Void

    @State private var globe = Entity()
    @State private var interior = Entity()
    @State private var viewer = PerspectiveCamera()
    @State private var lastDrag = CGSize.zero
    @State private var lastMoveTime = Date.distantPast
    @State private var lastMagnification: CGFloat = 1
    @State private var isWide = true

    public init(
        controller: SphereController,
        content: SphereImage,
        onFailure: @escaping (any Error) -> Void
    ) {
        self.controller = controller
        self.content = content
        self.onFailure = onFailure
    }

    public var body: some View {
        RealityView { scene in
            scene.camera = .virtual
            do {
                try await build()
            } catch {
                onFailure(error)
            }
            aim()
            scene.add(globe)
            scene.add(interior)
            scene.add(viewer)
        } update: { _ in
            aim()
        }
        .background(.black)
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.size.width > proxy.size.height
        } action: {
            isWide = $0
        }
        // The shape may be learned while the scene is still being built,
        // after which nothing else would aim the camera again.
        .onChange(of: isWide) { aim() }
        .gesture(drag.simultaneously(with: magnify))
        .onChange(of: controller.camera.viewpoint) { controller.stopGliding() }
        .onDisappear(perform: controller.stopGliding)
        .accessibilityLabel("Image on a sphere")
    }

    /// Points the camera and shows the sphere made for the viewpoint.
    private func aim() {
        let camera = controller.camera
        let isOutside = camera.viewpoint == .outside
        globe.isEnabled = isOutside
        interior.isEnabled = !isOutside
        globe.orientation = camera.globeOrientation
        // Outside, the angle spans the view's shorter side, so that the
        // whole globe fits.
        viewer.camera.fieldOfViewOrientation =
            isOutside && !isWide ? .horizontal : .vertical
        viewer.camera.fieldOfViewInDegrees =
            isOutside ? 45 : camera.fieldOfView
        viewer.position = SIMD3(0, 0, isOutside ? camera.distance : 0)
        viewer.orientation = isOutside
            ? simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
            : camera.lookOrientation
    }

    private var drag: some Gesture {
        // With no minimum distance, merely clicking stops a glide.
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                controller.stopGliding()
                if value.translation != lastDrag {
                    lastMoveTime = value.time
                }
                controller.turn(by: CGSize(
                    width: value.translation.width - lastDrag.width,
                    height: value.translation.height - lastDrag.height
                ))
                lastDrag = value.translation
            }
            .onEnded { value in
                lastDrag = .zero
                // A pointer that came to rest before release is not a flick.
                if value.time.timeIntervalSince(lastMoveTime) < 0.1 {
                    controller.startGliding(velocity: value.velocity)
                }
            }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                controller.zoom(by: value.magnification / lastMagnification)
                lastMagnification = value.magnification
            }
            .onEnded { _ in lastMagnification = 1 }
    }

    private func build() async throws {
        let texture = try await TextureResource(
            image: content.image,
            options: .init(semantic: .color)
        )
        var surface = UnlitMaterial(applyPostProcessToneMap: false)
        surface.color = .init(texture: .init(texture))
        // Cuts out uncovered areas, so the black shows through them.
        surface.opacityThreshold = 0.5
        surface.blending = .transparent(opacity: 1.0)

        var lines = UnlitMaterial(applyPostProcessToneMap: false)
        lines.color = .init(tint: .init(white: 0.6, alpha: 1))
        lines.faceCulling = .none

        for (parent, viewpoint) in [
            (globe, SphereViewpoint.outside), (interior, .inside),
        ] {
            parent.addChild(ModelEntity(
                mesh: try await MeshResource(from: [.panoramaSphere(
                    from: viewpoint,
                    longitudeSpan: content.longitudeSpan,
                    latitudeSpan: content.latitudeSpan
                )]),
                materials: [surface]
            ))
            parent.addChild(ModelEntity(
                mesh: try await MeshResource(from: [
                    .sphereWireframe(from: viewpoint),
                ]),
                materials: [lines]
            ))
        }
    }
}
