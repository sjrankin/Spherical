import SwiftUI

struct CaptureControlsView: View {
    let model: AppModel

    @State private var isConfirmingReset = false

    var body: some View {
        let session = model.capture
        VStack {
            Text(instruction)
                .multilineTextAlignment(.center)
            if let message = session.errorMessage {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            if session.isChoosingStart {
                HStack {
                    Button("Begin at Yellow Dot", systemImage: "scope",
                           action: session.beginAtSuggestedTarget)
                        .buttonStyle(.borderedProminent)
                    Button("Cancel", role: .cancel, action: session.reset)
                        .buttonStyle(.bordered)
                }
                .controlSize(.large)
            } else if let plan = session.plan {
                Text("\(session.shots.count) of \(plan.targets.count) photos")
                    .bold()
                HStack {
                    Button("Undo", systemImage: "arrow.uturn.backward",
                           action: session.undo)
                        .disabled(session.shots.isEmpty || session.isCapturing)
                    Button("Take Photo", systemImage: "camera") {
                        Task { await session.capture() }
                    }
                    .disabled(session.nextTarget == nil
                              || session.isCapturing || !session.isTracking)
                    Button("Start Over", systemImage: "trash") {
                        isConfirmingReset = true
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.large)
                Button("Stitch", systemImage: "globe", action: model.stitch)
                    .buttonStyle(.borderedProminent)
                    .disabled(session.shots.isEmpty || session.isCapturing)
            } else {
                Button("Start", systemImage: "play.fill", action: session.start)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!session.isTracking)
                ImageLoaderMenu()
                    .buttonStyle(.bordered)
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
        .confirmationDialog(
            "Start over?",
            isPresented: $isConfirmingReset,
            titleVisibility: .visible
        ) {
            Button("Start Over", role: .destructive, action: session.reset)
        } message: {
            Text("Photos already taken stay in the Files app.")
        }
    }

    private var instruction: String {
        let session = model.capture
        if !session.isTracking {
            return "Move the phone slowly to begin tracking."
        }
        if !session.isStarted {
            return "Face the center of your panorama, then tap Start."
        }
        if session.isChoosingStart {
            return "Tap the dot to start on. The yellow one is suggested."
        }
        if session.nextTarget == nil {
            return "All photos taken. Tap Stitch."
        }
        if session.aim.isTilted {
            return "Straighten the phone."
        }
        return "Aim at the yellow dot and hold still. "
            + "Turn around the phone, not your body."
    }
}
