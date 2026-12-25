import CoreGraphics
import Foundation
import ImageIO

/// An 8-bit RGBA image in memory, top row first.
nonisolated struct RGBAImage: Sendable {
    let width: Int
    let height: Int
    var pixels: [UInt8]

    init(width: Int, height: Int, pixels: [UInt8]? = nil) {
        self.width = width
        self.height = height
        self.pixels = pixels
            ?? [UInt8](repeating: 0, count: width * height * 4)
    }

    /// Draws an image into a new buffer of the given size.
    init(cgImage: CGImage, width: Int, height: Int) throws {
        self.init(width: width, height: height)
        let drawn = pixels.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                    data: buffer.baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return false }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0,
                                             width: width, height: height))
            return true
        }
        guard drawn else { throw StitchError.imageCreation }
    }

    init(contentsOf url: URL, width: Int, height: Int) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw StitchError.unreadablePhoto
        }
        try self.init(cgImage: image, width: width, height: height)
    }

    /// A smaller copy, used to separate broad color from fine detail.
    func resized(
        width newWidth: Int,
        height newHeight: Int
    ) throws -> RGBAImage {
        try RGBAImage(cgImage: makeCGImage(),
                      width: newWidth, height: newHeight)
    }

    func makeCGImage() throws -> CGImage {
        // Opaque images drop the alpha channel.
        let alphaInfo: CGImageAlphaInfo =
            hasTransparency ? .premultipliedLast : .noneSkipLast
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGBitmapInfo(rawValue: alphaInfo.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            throw StitchError.imageCreation
        }
        return image
    }

    /// Bilinear color sample at a pixel position, from 0 to 1.
    func color(at point: SIMD2<Float>) -> SIMD3<Float> {
        let x = min(max(point.x - 0.5, 0), Float(width - 1))
        let y = min(max(point.y - 0.5, 0), Float(height - 1))
        let left = Int(x)
        let top = Int(y)
        let right = min(left + 1, width - 1)
        let bottom = min(top + 1, height - 1)
        func rgb(_ x: Int, _ y: Int) -> SIMD3<Float> {
            let value = self[x, y]
            return SIMD3(Float(value.x), Float(value.y), Float(value.z)) / 255
        }
        let tx = x - Float(left)
        let upper = rgb(left, top) * (1 - tx) + rgb(right, top) * tx
        let lower = rgb(left, bottom) * (1 - tx) + rgb(right, bottom) * tx
        let ty = y - Float(top)
        return upper * (1 - ty) + lower * ty
    }

    subscript(x: Int, y: Int) -> SIMD4<UInt8> {
        get {
            let index = (y * width + x) * 4
            return SIMD4(pixels[index], pixels[index + 1],
                         pixels[index + 2], pixels[index + 3])
        }
        set {
            let index = (y * width + x) * 4
            for channel in 0..<4 {
                pixels[index + channel] = newValue[channel]
            }
        }
    }

    /// Whether any pixel is not fully opaque, as where no photo reached.
    var hasTransparency: Bool {
        pixels.withUnsafeBufferPointer { buffer in
            stride(from: 3, to: buffer.count, by: 4)
                .contains { buffer[$0] < 255 }
        }
    }
}
