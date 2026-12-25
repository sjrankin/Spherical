import CoreGraphics
import Foundation

/// A finished panorama: the files to save and a small image to show.
nonisolated struct PanoramaResult: Sendable {
    let fileURL: URL
    /// The covered part alone, when the panorama has areas missing.
    let croppedFileURL: URL?
    let preview: CGImage
}
