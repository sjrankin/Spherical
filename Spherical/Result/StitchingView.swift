import SwiftUI

struct StitchingView: View {
    let progress: Double
    let cancel: () -> Void

    var body: some View {
        VStack {
            ProgressView(value: progress) {
                Text("Stitching panorama")
            } currentValueLabel: {
                Text(progress, format: .percent.precision(.fractionLength(0)))
            }
            Button("Cancel", role: .cancel, action: cancel)
                .buttonStyle(.bordered)
        }
        .padding()
    }
}
