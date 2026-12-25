import SphericalCommon
import simd

/// Corrects small tracking errors by turning each photo until it matches
/// the photos it overlaps.
nonisolated struct RotationRefiner: Sendable {
    /// Largest correction applied to any photo, in radians.
    var maximumCorrection = Float(3).degreesAsRadians
    var passes = 2
    /// Width of the copies compared, in pixels.
    var comparisonWidth = 320
    /// Least correlation of fine detail that justifies moving a photo.
    var minimumMatch: Float = 0.35
    /// Cost per radian of straying from the tracked pose.
    private let posePull: Float = 0.3

    private let columns = 48
    private let rows = 36
    private let minimumSamples = 120

    @concurrent
    func refine(_ shots: [CapturedShot]) async throws -> [CapturedShot] {
        var views: [AlignmentView] = []
        for shot in shots {
            try Task.checkCancellation()
            let size = shot.intrinsics.imageSize
            let width = comparisonWidth
            let height = Int((Float(width) * size.y / size.x).rounded())
            let image = try RGBAImage(contentsOf: shot.imageURL,
                                      width: width, height: height)
            views.append(AlignmentView(
                image: GrayImage(image),
                intrinsics: shot.intrinsics.scaled(toWidth: width,
                                                   height: height),
                rotation: shot.rotation
            ))
        }
        let rotations = try refinedRotations(for: views)
        return zip(shots, rotations).map { shot, rotation in
            var shot = shot
            shot.rotation = rotation
            return shot
        }
    }

    /// The first photo stays fixed as the reference.
    func refinedRotations(
        for views: [AlignmentView]
    ) throws -> [simd_float3x3] {
        let original = views.map(\.rotation)
        guard views.count > 1 else { return original }
        var views = views.map { view in
            AlignmentView(
                image: view.image.highPassed(radius: view.image.width / 16),
                intrinsics: view.intrinsics,
                rotation: view.rotation
            )
        }
        for _ in 0..<passes {
            for index in views.indices.dropFirst() {
                try Task.checkCancellation()
                views[index].rotation = bestRotation(
                    for: index,
                    in: views,
                    original: original[index]
                )
            }
        }
        return views.map(\.rotation)
    }

    private func bestRotation(
        for index: Int,
        in views: [AlignmentView],
        original: simd_float3x3
    ) -> simd_float3x3 {
        let view = views[index]
        let reach = view.intrinsics.portraitVerticalFieldOfView * 1.2
        let neighbors = views.indices.filter { other in
            other != index && view.rotation.cameraForward
                .angle(to: views[other].rotation.cameraForward) < reach
        }.map { views[$0] }
        guard !neighbors.isEmpty else { return view.rotation }

        // Sample points once; only their world direction changes.
        var samples: [(direction: SIMD3<Float>, value: Float)] = []
        // The margin avoids the edges, where the filter is lopsided.
        let margin = Float(view.image.width / 16)
        let inner = view.intrinsics.imageSize - 2 * margin
        for row in 0..<rows {
            for column in 0..<columns {
                let pixel = margin + inner * SIMD2(
                    (Float(column) + 0.5) / Float(columns),
                    (Float(row) + 0.5) / Float(rows)
                )
                samples.append((view.intrinsics.direction(for: pixel),
                                view.image.sample(pixel)))
            }
        }

        /// How badly the photo matches its neighbors, from 0 to 2.
        func mismatch(_ rotation: simd_float3x3) -> Float? {
            var total: Float = 0
            var weight = 0
            for neighbor in neighbors {
                let toNeighbor = neighbor.rotation.transpose * rotation
                var first: [Float] = []
                var second: [Float] = []
                for sample in samples {
                    guard let pixel = neighbor.intrinsics
                        .pixel(for: toNeighbor * sample.direction) else {
                        continue
                    }
                    first.append(sample.value)
                    second.append(neighbor.image.sample(pixel))
                }
                guard first.count >= minimumSamples,
                      let match = correlation(first, second) else {
                    continue
                }
                total += (1 - match) * Float(first.count)
                weight += first.count
            }
            guard weight > 0 else { return nil }
            return total / Float(weight)
        }

        func cost(_ rotation: simd_float3x3) -> Float? {
            guard let value = mismatch(rotation) else { return nil }
            let turned = simd_quatf(rotation * original.transpose).angle
            return value + posePull * abs(turned)
        }

        var best = view.rotation
        guard var bestCost = cost(best) else { return best }
        var step = Float(0.8).degreesAsRadians
        let smallestStep = Float(0.05).degreesAsRadians
        let axes = [SIMD3<Float>(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)]
        while step >= smallestStep {
            var improved = false
            for axis in axes {
                for sign: Float in [1, -1] {
                    let candidate = simd_float3x3(
                        simd_quatf(angle: sign * step, axis: axis)
                    ) * best
                    let turned = simd_quatf(candidate * original.transpose)
                    guard abs(turned.angle) <= maximumCorrection,
                          let value = cost(candidate),
                          value < bestCost else { continue }
                    best = candidate
                    bestCost = value
                    improved = true
                }
            }
            if !improved { step /= 2 }
        }
        // Without enough shared detail, trust the tracking.
        guard let final = mismatch(best), 1 - final >= minimumMatch else {
            return original
        }
        return best
    }

    /// Zero-mean normalized correlation, which ignores brightness and
    /// contrast differences. `nil` when either side has no texture.
    private func correlation(_ first: [Float], _ second: [Float]) -> Float? {
        let count = Float(first.count)
        let firstMean = first.reduce(0, +) / count
        let secondMean = second.reduce(0, +) / count
        var product: Float = 0
        var firstSquares: Float = 0
        var secondSquares: Float = 0
        for (a, b) in zip(first, second) {
            let x = a - firstMean
            let y = b - secondMean
            product += x * y
            firstSquares += x * x
            secondSquares += y * y
        }
        let minimumVariance = 0.0001 * count
        guard firstSquares > minimumVariance,
              secondSquares > minimumVariance else { return nil }
        return product / (firstSquares * secondSquares).squareRoot()
    }
}
