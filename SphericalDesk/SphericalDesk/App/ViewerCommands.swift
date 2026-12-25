import SwiftUI

/// The menu bar items for opening and looking at images.
struct ViewerCommands: Commands {
    let model: ViewerModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open…", systemImage: "folder") {
                model.isPickingFile = true
            }
            .keyboardShortcut("o")
            Button("Open from Photos…",
                   systemImage: "photo.on.rectangle") {
                model.isPickingPhoto = true
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])
        }
        CommandGroup(before: .toolbar) {
            Button("Zoom In", systemImage: "plus.magnifyingglass") {
                model.zoom(by: ViewerModel.zoomStep)
            }
            .keyboardShortcut("+")
            .disabled(model.image == nil)
            Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                model.zoom(by: 1 / ViewerModel.zoomStep)
            }
            .keyboardShortcut("-")
            .disabled(model.image == nil)
            Button("Reset View", systemImage: "scope") {
                model.resetView()
            }
            .keyboardShortcut("0")
            .disabled(model.image == nil)
            Divider()
            ForEach(ViewMode.allCases.enumerated(), id: \.element) {
                index, mode in
                Button(mode.title) { model.mode = mode }
                    .keyboardShortcut(KeyEquivalent(
                        Character(String(index + 1))
                    ))
                    .disabled(model.image == nil)
            }
            Divider()
        }
    }
}
