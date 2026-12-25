import Foundation
import ImageIO
import UniformTypeIdentifiers

extension RGBAImage {
    /// Writes a plain PNG of the covered part of an incomplete panorama. It
    /// is no longer a full sphere, so it gets no GPano metadata.
    ///
    /// - Returns: The file, named "panorama-cropped.png", or nil when the
    ///   panorama has nothing missing.
    nonisolated func writeCroppedPanorama(in directory: URL) throws -> URL? {
        guard let cropped = croppedToContent() else { return nil }
        let url = directory.appending(path: "panorama-cropped.png")
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else { throw StitchError.imageCreation }
        CGImageDestinationAddImage(
            destination, try cropped.makeCGImage(), nil
        )
        guard CGImageDestinationFinalize(destination) else {
            throw StitchError.imageCreation
        }
        return url
    }

    /// Writes the panorama as a PNG, which keeps uncovered areas
    /// transparent, tagged with Google's Photo Sphere (GPano) metadata so
    /// that 360° viewers recognize it as equirectangular.
    ///
    /// - Returns: The file that was written, named "panorama.png".
    nonisolated func writePanorama(in directory: URL) throws -> URL {
        let url = directory.appending(path: "panorama.png")
        let namespace = "http://ns.google.com/photos/1.0/panorama/" as CFString
        let prefix = "GPano" as CFString
        let metadata = CGImageMetadataCreateMutable()
        guard CGImageMetadataRegisterNamespaceForPrefix(
            metadata, namespace, prefix, nil
        ) else { throw StitchError.imageCreation }

        let values: [String: String] = [
            "ProjectionType": "equirectangular",
            "UsePanoramaViewer": "True",
            "FullPanoWidthPixels": String(width),
            "FullPanoHeightPixels": String(height),
            "CroppedAreaImageWidthPixels": String(width),
            "CroppedAreaImageHeightPixels": String(height),
            "CroppedAreaLeftPixels": "0",
            "CroppedAreaTopPixels": "0",
        ]
        for (name, value) in values {
            guard let tag = CGImageMetadataTagCreate(
                namespace, prefix, name as CFString, .string,
                value as CFString
            ), CGImageMetadataSetTagWithPath(
                metadata, nil, "GPano:\(name)" as CFString, tag
            ) else { throw StitchError.imageCreation }
        }

        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else { throw StitchError.imageCreation }
        CGImageDestinationAddImageAndMetadata(
            destination, try makeCGImage(), metadata, nil
        )
        guard CGImageDestinationFinalize(destination) else {
            throw StitchError.imageCreation
        }
        return url
    }
}
