import CoreGraphics

extension CGImage {
    /// A copy redrawn as 8-bit sRGB with alpha, which every texture loader
    /// accepts, whatever the file held.
    nonisolated func redrawnPlain() throws -> CGImage {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { throw SphereImageError.drawing }
        context.draw(self, in: CGRect(x: 0, y: 0,
                                      width: width, height: height))
        guard let copy = context.makeImage() else {
            throw SphereImageError.drawing
        }
        return copy
    }
}
