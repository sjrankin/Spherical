/// Where one photo is used, on a small equirectangular canvas.
nonisolated struct SeamMask: Sendable {
    let width: Int
    let height: Int
    let values: [UInt8]

    /// A feathered copy, wrapping around horizontally.
    func blurred(radius: Int) -> SeamMask {
        let span = 2 * radius + 1
        var across = [Int](repeating: 0, count: width * height)
        for y in 0..<height {
            var sum = 0
            for offset in -radius...radius {
                sum += Int(values[y * width + (offset + width) % width])
            }
            for x in 0..<width {
                across[y * width + x] = sum
                sum += Int(values[y * width + (x + radius + 1) % width])
                sum -= Int(values[y * width + (x - radius + width) % width])
            }
        }
        var result = values
        for x in 0..<width {
            for y in 0..<height {
                var sum = 0
                for offset in -radius...radius {
                    let row = min(max(y + offset, 0), height - 1)
                    sum += across[row * width + x]
                }
                result[y * width + x] = UInt8(sum / (span * span))
            }
        }
        return SeamMask(width: width, height: height, values: result)
    }
}
