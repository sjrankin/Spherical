import CoreGraphics
import Foundation
import ImageIO

/// An image and how much of the sphere it covers, centered on the front.
public nonisolated struct SphereImage: Identifiable, Sendable {
    /// Arc given to the longer side of an ordinary picture. At the starting
    /// zoom this looks about half as wide as the visible sphere.
    public static let flatSpan = Float.pi / 4
    /// Largest texture side used unless a client asks otherwise, in pixels.
    public static let defaultMaximumSide = 4096

    public let id = UUID()
    public let image: CGImage
    public let longitudeSpan: Float
    public let latitudeSpan: Float

    /// A finished panorama, which wraps the whole sphere.
    public init(panorama: CGImage) {
        image = panorama
        longitudeSpan = 2 * .pi
        latitudeSpan = .pi
    }

    /// Decodes away from the main actor, since a large image takes most of
    /// a second.
    @concurrent
    public static func decoding(
        _ data: Data,
        maximumSide: Int = defaultMaximumSide
    ) async throws -> SphereImage {
        try SphereImage(data: data, maximumSide: maximumSide)
    }

    /// Reads and decodes a file away from the main actor.
    @concurrent
    public static func reading(
        _ url: URL,
        maximumSide: Int = defaultMaximumSide
    ) async throws -> SphereImage {
        try SphereImage(data: Data(contentsOf: url), maximumSide: maximumSide)
    }

    /// Reads any image file. One that is twice as wide as it is tall, or is
    /// tagged as equirectangular, wraps the sphere. Anything else becomes a
    /// patch on the front.
    public init(
        data: Data,
        maximumSide: Int = defaultMaximumSide
    ) throws {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Turns the picture the way it was taken.
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumSide,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(
                source, 0, options
              ) else {
            throw SphereImageError.unreadable
        }
        let projection = CGImageSourceCopyMetadataAtIndex(source, 0, nil)
            .flatMap {
                CGImageMetadataCopyStringValueWithPath(
                    $0, nil, "GPano:ProjectionType" as CFString
                ) as String?
            }
        // Redrawn in a plain format that every texture loader accepts.
        image = try picture.redrawnPlain()

        let width = Float(picture.width)
        let height = Float(picture.height)
        if projection == "equirectangular" || abs(width / height - 2) < 0.02 {
            longitudeSpan = 2 * .pi
            latitudeSpan = .pi
        } else {
            let longest = max(width, height)
            longitudeSpan = Self.flatSpan * width / longest
            latitudeSpan = Self.flatSpan * height / longest
        }
    }
}
