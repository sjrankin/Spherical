import SwiftUI

struct CaptureView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let session = model.capture
        if session.isSupported {
            VStack(spacing: 0) {
                ZStack {
                    CameraPreviewView(session: session.arSession)
                    TargetOverlayView(session: session)
                }
                .onGeometryChange(for: CGSize.self, of: \.size) { size in
                    session.viewportSize = size
                }
                .clipped()
                CaptureControlsView(model: model)
            }
            .task {
                // Resuming with photos taken must keep the same world, or
                // their positions would no longer agree.
                if !session.isStarted { session.run() }
                else { session.resume() }
                UIApplication.shared.isIdleTimerDisabled = true
                await session.follow()
            }
            .onDisappear {
                session.pause()
                UIApplication.shared.isIdleTimerDisabled = false
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { session.resume() }
            }
        } else {
            ContentUnavailableView {
                Label("Camera Tracking Unavailable",
                      systemImage: "camera.metering.unknown")
            } description: {
                Text("Capture needs a device with AR world tracking.")
            } actions: {
                ImageLoaderMenu()
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
