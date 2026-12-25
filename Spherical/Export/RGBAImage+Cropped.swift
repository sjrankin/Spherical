import Foundation

extension RGBAImage {
    /// The smallest rectangle of a panorama that holds everything the photos
    /// covered, or nil when nothing is missing. The left and right edges of a
    /// panorama meet, so the rectangle may run across them.
    nonisolated func croppedToContent() -> RGBAImage? {
        guard hasTransparency else { return nil }
        var usedColumns = [Bool](repeating: false, count: width)
        var top = height
        var bottom = -1
        pixels.withUnsafeBufferPointer { buffer in
            for y in 0..<height {
                for x in 0..<width where buffer[(y * width + x) * 4 + 3] > 0 {
                    usedColumns[x] = true
                    top = min(top, y)
                    bottom = y
                }
            }
        }
        guard bottom >= 0 else { return nil }

        // Leave out the widest run of empty columns, going around twice so
        // that a run across the edges is counted whole.
        var gap = (end: 0, length: 0)
        var run = 0
        for index in 0..<(width * 2) {
            run = usedColumns[index % width] ? 0 : run + 1
            if run > gap.length { gap = ((index + 1) % width, run) }
        }
        let left = gap.end
        let newWidth = width - gap.length

        var cropped = [UInt8]()
        cropped.reserveCapacity(newWidth * (bottom - top + 1) * 4)
        let firstPart = min(newWidth, width - left)
        for y in top...bottom {
            let row = y * width
            cropped += pixels[(row + left) * 4..<(row + left + firstPart) * 4]
            cropped += pixels[row * 4..<(row + newWidth - firstPart) * 4]
        }
        return RGBAImage(width: newWidth, height: bottom - top + 1,
                         pixels: cropped)
    }
}
