import simd

/// A small grayscale copy of a photo, used to line photos up.
nonisolated struct GrayImage: Sendable {
    let width: Int
    let height: Int
    let values: [Float]

    init(width: Int, height: Int, values: [Float]) {
        self.width = width
        self.height = height
        self.values = values
    }

    init(_ image: RGBAImage) {
        width = image.width
        height = image.height
        values = stride(from: 0, to: image.pixels.count, by: 4).map { index in
            let red = Float(image.pixels[index])
            let green = Float(image.pixels[index + 1])
            let blue = Float(image.pixels[index + 2])
            return (0.299 * red + 0.587 * green + 0.114 * blue) / 255
        }
    }

    /// Fine detail only: each value minus the mean of the square around
    /// it. This removes lighting and lens shading.
    func highPassed(radius: Int) -> GrayImage {
        // Running totals make each square's sum four lookups.
        let stride = width + 1
        var totals = [Double](repeating: 0, count: stride * (height + 1))
        for y in 0..<height {
            var row = 0.0
            for x in 0..<width {
                row += Double(values[y * width + x])
                totals[(y + 1) * stride + x + 1] =
                    totals[y * stride + x + 1] + row
            }
        }
        var result = values
        for y in 0..<height {
            let top = max(0, y - radius)
            let bottom = min(height, y + radius + 1)
            for x in 0..<width {
                let left = max(0, x - radius)
                let right = min(width, x + radius + 1)
                let sum = totals[bottom * stride + right]
                    - totals[top * stride + right]
                    - totals[bottom * stride + left]
                    + totals[top * stride + left]
                let area = (bottom - top) * (right - left)
                result[y * width + x] -= Float(sum / Double(area))
            }
        }
        return GrayImage(width: width, height: height, values: result)
    }

    /// Bilinear sample at a pixel position, clamped to the edges.
    func sample(_ point: SIMD2<Float>) -> Float {
        let x = simd_clamp(point.x - 0.5, 0, Float(width - 1))
        let y = simd_clamp(point.y - 0.5, 0, Float(height - 1))
        let left = Int(x)
        let top = Int(y)
        let right = min(left + 1, width - 1)
        let bottom = min(top + 1, height - 1)
        let tx = x - Float(left)
        let ty = y - Float(top)
        let upper = values[top * width + left] * (1 - tx)
            + values[top * width + right] * tx
        let lower = values[bottom * width + left] * (1 - tx)
            + values[bottom * width + right] * tx
        return upper * (1 - ty) + lower * ty
    }
}
