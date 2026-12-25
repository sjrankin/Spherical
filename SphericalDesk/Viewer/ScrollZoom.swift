import AppKit
import SphericalCommon
import SwiftUI

/// Zooms with a mouse wheel or a two-finger scroll while the pointer is over
/// the view. SwiftUI has no gesture for scrolling, so this watches AppKit's
/// events.
struct ScrollZoom: ViewModifier {
    let controller: SphereController

    @State private var isHovering = false
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onHover { isHovering = $0 }
            .onAppear {
                monitor = NSEvent.addLocalMonitorForEvents(
                    matching: .scrollWheel
                ) { event in
                    guard isHovering else { return event }
                    // A wheel reports a few lines, a trackpad many points.
                    let speed = event.hasPreciseScrollingDeltas ? 0.005 : 0.05
                    controller.zoom(by: exp(event.scrollingDeltaY * speed))
                    return nil
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}
