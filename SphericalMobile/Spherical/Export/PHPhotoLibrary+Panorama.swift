import Foundation
import Photos

extension PHPhotoLibrary {
    /// The name a panorama saved at `date` gets, such as
    /// `Spherical_2026-12-24_14.05.09.png`. The time is local. Its cropped
    /// copy ends in `_cropped.png`.
    nonisolated static func panoramaFilename(
        at date: Date,
        timeZone: TimeZone = .current,
        isCropped: Bool = false
    ) -> String {
        let stamp = date.formatted(Date.VerbatimFormatStyle(
            format: """
            \(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)_\
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\
            .\(minute: .twoDigits).\(second: .twoDigits)
            """,
            timeZone: timeZone,
            calendar: Calendar(identifier: .gregorian)
        ))
        return "Spherical_\(stamp)\(isCropped ? "_cropped" : "").png"
    }

    /// Adds the files to the photo library unchanged, keeping their
    /// metadata. They are saved together or not at all.
    nonisolated static func savePanorama(
        at url: URL,
        cropped croppedURL: URL?
    ) async throws {
        let status = await requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.denied
        }
        let now = Date.now
        var files = [(url, panoramaFilename(at: now))]
        if let croppedURL {
            files.append(
                (croppedURL, panoramaFilename(at: now, isCropped: true))
            )
        }
        try await shared().performChanges {
            for (fileURL, filename) in files {
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = filename
                PHAssetCreationRequest.forAsset().addResource(
                    with: .photo, fileURL: fileURL, options: options
                )
            }
        }
    }
}
