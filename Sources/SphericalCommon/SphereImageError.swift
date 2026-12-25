import Foundation

public nonisolated enum SphereImageError: LocalizedError {
    case unreadable
    case drawing

    public var errorDescription: String? {
        switch self {
        case .unreadable: "The image could not be read."
        case .drawing: "The image could not be prepared for display."
        }
    }
}
