import CoreImage
import CoreVideo
import Foundation

extension CVPixelBuffer {
    /// Scales the camera image to the given width and writes it as a JPEG.
    /// Returns the size of the written image.
    nonisolated func writeJPEG(
        to url: URL,
        width targetWidth: Int
    ) throws -> (width: Int, height: Int) {
        let image = CIImage(cvPixelBuffer: self)
        let sourceWidth = CVPixelBufferGetWidth(self)
        let sourceHeight = CVPixelBufferGetHeight(self)
        let scale = min(1, Double(targetWidth) / Double(sourceWidth))
        let width = Int((Double(sourceWidth) * scale).rounded())
        let height = Int((Double(sourceHeight) * scale).rounded())
        let scaled = image.transformed(by: CGAffineTransform(
            scaleX: Double(width) / Double(sourceWidth),
            y: Double(height) / Double(sourceHeight)
        ))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
            throw CaptureError.imageEncoding
        }
        try CIContext().writeJPEGRepresentation(
            of: scaled.cropped(to: CGRect(x: 0, y: 0,
                                          width: width, height: height)),
            to: url,
            colorSpace: colorSpace
        )
        return (width, height)
    }
}
