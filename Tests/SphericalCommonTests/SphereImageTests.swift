import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import SphericalCommon

struct SphereImageTests {
    /// A blank PNG, optionally tagged the way 360° cameras tag theirs.
    private func png(
        width: Int,
        height: Int,
        isTagged: Bool = false
    ) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let image = try #require(context.makeImage())
        let metadata = CGImageMetadataCreateMutable()
        if isTagged {
            let namespace = "http://ns.google.com/photos/1.0/panorama/"
            #expect(CGImageMetadataRegisterNamespaceForPrefix(
                metadata, namespace as CFString, "GPano" as CFString, nil
            ))
            #expect(CGImageMetadataSetValueWithPath(
                metadata, nil, "GPano:ProjectionType" as CFString,
                "equirectangular" as CFString
            ))
        }
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil
        ))
        CGImageDestinationAddImageAndMetadata(destination, image, metadata, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func twiceAsWideAsTallWrapsTheSphere() throws {
        let content = try SphereImage(data: png(width: 64, height: 32))
        #expect(content.longitudeSpan == 2 * .pi)
        #expect(content.latitudeSpan == .pi)
    }

    @Test func taggedImageWrapsTheSphere() throws {
        let content = try SphereImage(
            data: png(width: 40, height: 30, isTagged: true)
        )
        #expect(content.longitudeSpan == 2 * .pi)
    }

    @Test(arguments: [(400, 300), (300, 400)])
    func ordinaryPictureBecomesAPatch(width: Int, height: Int) throws {
        let content = try SphereImage(data: png(width: width, height: height))
        let longest = max(content.longitudeSpan, content.latitudeSpan)
        #expect(abs(longest - .pi / 4) < 1e-5)
        let shape = content.longitudeSpan / content.latitudeSpan
        #expect(abs(shape - Float(width) / Float(height)) < 1e-5)
    }

    @Test func unreadableDataIsReported() {
        #expect(throws: SphereImageError.self) {
            try SphereImage(data: Data([1, 2, 3]))
        }
    }
}
