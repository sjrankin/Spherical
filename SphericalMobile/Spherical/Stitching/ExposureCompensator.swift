import SphericalCommon
import simd

/// Evens out brightness between photos. Where two photos see the same
/// direction they should show the same color, so this finds one gain per
/// photo, plus a darkening toward the corners shared by all of them, that
/// best makes that true.
nonisolated struct ExposureCompensator: Sendable {
    private let columns = 32
    private let rows = 24
    /// Differences (natural log) beyond this count for less, so that moved
    /// objects and parallax do not steer the result.
    private let outlierThreshold = 0.08

    /// Two sightings of one direction.
    private struct Pair {
        let first: Int
        let second: Int
        /// Log of the color in the first photo minus that in the second.
        let difference: SIMD3<Float>
        let radius2: Float
        let radius4: Float
    }

    func corrections(for views: [ExposureView]) -> [PhotoCorrection] {
        var result = [PhotoCorrection](
            repeating: PhotoCorrection(),
            count: views.count
        )
        let pairs = overlaps(in: views)
        guard !pairs.isEmpty else { return result }
        for channel in 0..<3 {
            guard let values = solve(pairs, channel: channel,
                                     count: views.count) else { continue }
            for index in views.indices {
                result[index].gain[channel] = Float(values[index])
                result[index].falloff2[channel] = Float(values[views.count])
                result[index].falloff4[channel] =
                    Float(values[views.count + 1])
            }
        }
        return result
    }

    private func overlaps(in views: [ExposureView]) -> [Pair] {
        var pairs: [Pair] = []
        for first in views.indices {
            let a = views[first]
            for second in views.indices where second > first {
                let b = views[second]
                let toSecond = b.rotation.transpose * a.rotation
                for row in 0..<rows {
                    for column in 0..<columns {
                        let pixel = a.intrinsics.imageSize * SIMD2(
                            (Float(column) + 0.5) / Float(columns),
                            (Float(row) + 0.5) / Float(rows)
                        )
                        let direction = a.intrinsics.direction(for: pixel)
                        guard let other = b.intrinsics
                            .pixel(for: toSecond * direction) else { continue }
                        let colorA = a.image.color(at: pixel)
                        let colorB = b.image.color(at: other)
                        // Clipped and nearly black pixels say nothing.
                        guard simd_reduce_min(simd_min(colorA, colorB)) > 0.03,
                              simd_reduce_max(simd_max(colorA, colorB)) < 0.97
                        else { continue }
                        let ra = a.intrinsics.radiusSquared(of: pixel)
                        let rb = b.intrinsics.radiusSquared(of: other)
                        pairs.append(Pair(
                            first: first,
                            second: second,
                            difference: SIMD3(
                                log(colorA.x / colorB.x),
                                log(colorA.y / colorB.y),
                                log(colorA.z / colorB.z)
                            ),
                            radius2: ra - rb,
                            radius4: ra * ra - rb * rb
                        ))
                    }
                }
            }
        }
        return pairs
    }

    /// Weighted least squares, reweighted to discount outliers. The unknowns
    /// are a gain per photo followed by the two falloff terms.
    private func solve(
        _ pairs: [Pair],
        channel: Int,
        count: Int
    ) -> [Double]? {
        let size = count + 2
        var solution = [Double](repeating: 0, count: size)
        for _ in 0..<5 {
            var matrix = [[Double]](
                repeating: [Double](repeating: 0, count: size),
                count: size
            )
            var values = [Double](repeating: 0, count: size)
            // A slight pull toward no correction fixes the overall level.
            for index in 0..<size { matrix[index][index] = 0.01 }
            for pair in pairs {
                let terms = [
                    (pair.first, 1.0),
                    (pair.second, -1.0),
                    (count, Double(pair.radius2)),
                    (count + 1, Double(pair.radius4)),
                ]
                let target = Double(pair.difference[channel])
                let predicted = terms.reduce(0) { $0 + solution[$1.0] * $1.1 }
                let error = abs(target - predicted)
                let weight = min(1, outlierThreshold / max(error, 1e-9))
                for (row, x) in terms {
                    values[row] += weight * x * target
                    for (column, y) in terms {
                        matrix[row][column] += weight * x * y
                    }
                }
            }
            guard let next = matrix.solving(values) else { return nil }
            solution = next
        }
        return solution
    }
}
