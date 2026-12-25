import SwiftUI

@main
struct SphericalDeskApp: App {
    @State private var model = ViewerModel()

    var body: some Scene {
        // A single window, so that closing it quits the app.
        Window("SphericalDesk", id: "viewer") {
            ViewerView(model: model)
        }
        .commands {
            ViewerCommands(model: model)
        }
    }
}
