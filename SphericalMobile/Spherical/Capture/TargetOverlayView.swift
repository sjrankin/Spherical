import SwiftUI

/// Dots marking where to take photos, a reticle to aim with, and an arrow
/// toward the next dot when it is off screen.
struct TargetOverlayView: View {
    let session: CaptureSession

    @ScaledMetric private var dotSize = 28
    @ScaledMetric private var touchSize = 48
    @ScaledMetric private var reticleSize = 64

    var body: some View {
        ZStack {
            ForEach(session.markers) { marker in
                Button {
                    session.select(targetID: marker.id)
                } label: {
                    Image(systemName: marker.isDone
                          ? "checkmark.circle.fill" : "circle.fill")
                        .resizable()
                        .frame(width: dotSize, height: dotSize)
                        .foregroundStyle(color(for: marker))
                        .frame(width: touchSize, height: touchSize)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .disabled(marker.isDone)
                .accessibilityLabel(
                    marker.isNext ? "Next photo" : "Photograph this spot next"
                )
                .position(marker.position)
            }
            // Aiming aids, which must not block taps on the dots.
            Group {
                ReticleView()
                    .frame(width: reticleSize, height: reticleSize)
                Circle()
                    .trim(from: 0, to: CGFloat(session.aim.progress))
                    .stroke(.green, lineWidth: 5)
                    .rotationEffect(.degrees(-90))
                    .frame(width: reticleSize, height: reticleSize)
                if let angle = session.offscreenAngle {
                    Image(systemName: "arrow.right")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.yellow)
                        .offset(x: reticleSize)
                        .rotationEffect(.radians(angle))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func color(for marker: TargetMarker) -> Color {
        if marker.isDone { return .green }
        return marker.isNext ? .yellow : .white.opacity(0.5)
    }
}
