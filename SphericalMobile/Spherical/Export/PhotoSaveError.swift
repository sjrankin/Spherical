import Foundation

nonisolated enum PhotoSaveError: LocalizedError {
    case denied

    var errorDescription: String? {
        "Allow Spherical to add photos in Settings, then try again."
    }
}
