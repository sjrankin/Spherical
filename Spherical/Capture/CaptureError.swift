import Foundation

nonisolated enum CaptureError: LocalizedError {
    case imageEncoding

    var errorDescription: String? {
        switch self {
        case .imageEncoding: "The photo could not be saved."
        }
    }
}
