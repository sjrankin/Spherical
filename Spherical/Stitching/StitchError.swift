import Foundation

nonisolated enum StitchError: LocalizedError {
    case noPhotos
    case metalUnavailable
    case unreadablePhoto
    case imageCreation

    var errorDescription: String? {
        switch self {
        case .noPhotos: "There are no photos to stitch."
        case .metalUnavailable: "The graphics processor is not available."
        case .unreadablePhoto: "One of the photos could not be read."
        case .imageCreation: "The panorama image could not be created."
        }
    }
}
