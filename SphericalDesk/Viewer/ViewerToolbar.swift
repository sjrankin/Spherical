import SphericalCommon
import SwiftUI

struct ViewerToolbar: ToolbarContent {
    @Bindable var model: ViewerModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Menu("Open", systemImage: "folder") {
                Button("From Files…", systemImage: "folder") {
                    model.isPickingFile = true
                }
                Button("From Photos…", systemImage: "photo.on.rectangle") {
                    model.isPickingPhoto = true
                }
            }
        }
        ToolbarItem(placement: .principal) {
            Picker("Viewpoint", selection: $model.sphere.camera.viewpoint) {
                ForEach(SphereViewpoint.allCases, id: \.self) {
                    Text($0.title)
                }
            }
            .pickerStyle(.segmented)
            .disabled(model.image == nil)
        }
        ToolbarItemGroup {
            Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                model.sphere.zoom(by: 1 / ViewerModel.zoomStep)
            }
            Button("Zoom In", systemImage: "plus.magnifyingglass") {
                model.sphere.zoom(by: ViewerModel.zoomStep)
            }
        }
    }
}
