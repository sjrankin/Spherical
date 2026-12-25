import Foundation
import ImageIO
import SphericalCommon
import simd
import Testing
@testable import Spherical

struct PanoramaStitcherTests {
    @Test func stitchedSphereMatchesTheWorld() async throws {
        let sphere = SyntheticSphere()
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let center: Float = 0.7
        let shots = try sphere.plan.targets.map { target in
            try sphere.shot(
                rotation: .portraitCamera(
                    longitude: center + target.yaw,
                    latitude: target.pitch
                ),
                targetID: target.id,
                in: directory
            )
        }

        var stitcher = PanoramaStitcher()
        stitcher.outputWidth = 512
        stitcher.stripHeight = 60
        let result = try await stitcher.stitch(shots, centerLongitude: center)

        #expect(result.width == 512)
        #expect(result.height == 256)
        #expect(!result.hasTransparency)
        var total: Float = 0
        var worst: Float = 0
        for y in 0..<result.height {
            let latitude = .pi / 2
                - (Float(y) + 0.5) / Float(result.height) * .pi
            for x in 0..<result.width {
                let longitude = (Float(x) + 0.5) / Float(result.width)
                    * 2 * .pi - .pi + center
                let expected = sphere.color(.direction(
                    longitude: longitude, latitude: latitude
                ))
                let pixel = result[x, y]
                let actual = SIMD3<Float>(Float(pixel.x), Float(pixel.y),
                                          Float(pixel.z)) / 255
                let error = simd_reduce_max(simd_abs(actual - expected))
                total += error
                worst = max(worst, error)
            }
        }
        #expect(total / Float(result.width * result.height) < 0.02)
        #expect(worst < 0.12)
    }

    @Test func unevenPhotoBrightnessIsEvenedOut() async throws {
        let sphere = SyntheticSphere()
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shots = try sphere.plan.targets.map { target in
            try sphere.shot(
                rotation: .portraitCamera(
                    longitude: target.yaw,
                    latitude: target.pitch
                ),
                targetID: target.id,
                in: directory,
                // Exposures from 0.85 to 1.15, and darkened corners.
                gain: 0.85 + 0.05 * Float(target.id * 3 % 7),
                falloff: 0.25
            )
        }

        var stitcher = PanoramaStitcher()
        stitcher.outputWidth = 512
        let result = try await stitcher.stitch(shots, centerLongitude: 0)

        // The overall exposure is arbitrary, so compare after matching it.
        var ratios: [Float] = []
        for y in stride(from: 4, to: result.height, by: 8) {
            let latitude = .pi / 2
                - (Float(y) + 0.5) / Float(result.height) * .pi
            for x in stride(from: 4, to: result.width, by: 8) {
                let longitude = (Float(x) + 0.5) / Float(result.width)
                    * 2 * .pi - .pi
                let expected = sphere.color(.direction(
                    longitude: longitude, latitude: latitude
                ))
                let pixel = result[x, y]
                let actual = Float(pixel.x) + Float(pixel.y) + Float(pixel.z)
                ratios.append(actual / 255 / expected.sum())
            }
        }
        let mean = ratios.reduce(0, +) / Float(ratios.count)
        let spread = (ratios.map { ($0 / mean - 1) * ($0 / mean - 1) }
            .reduce(0, +) / Float(ratios.count)).squareRoot()
        print("Brightness spread:", spread)
        #expect(spread < 0.025)
    }

    /// When photos disagree, as nearby things do after the phone moves,
    /// each spot should come from one of them, not a blend of the two.
    @Test func disagreeingPhotosAreNotDoubled() async throws {
        let sphere = SyntheticSphere()
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let error = simd_float3x3(simd_quatf(
            angle: Float(10).degreesAsRadians,
            axis: SIMD3(0, 1, 0)
        ))
        var shots = try [0, 0.5].enumerated().map { index, longitude in
            try sphere.shot(
                rotation: .portraitCamera(
                    longitude: Float(longitude),
                    latitude: 0
                ),
                targetID: index,
                in: directory
            )
        }
        // The second photo now shows everything 10 degrees out of place.
        shots[1].rotation = error * shots[1].rotation

        var stitcher = PanoramaStitcher()
        stitcher.outputWidth = 1024
        let result = try await stitcher.stitch(shots, centerLongitude: 0)

        // The band around the horizon where the two photos overlap.
        var doubled = 0
        var total = 0
        for y in 216..<296 {
            let latitude = .pi / 2
                - (Float(y) + 0.5) / Float(result.height) * .pi
            for x in 525..<590 {
                let longitude = (Float(x) + 0.5) / Float(result.width)
                    * 2 * .pi - .pi
                let direction = SIMD3<Float>.direction(
                    longitude: longitude, latitude: latitude
                )
                let pixel = result[x, y]
                let actual = SIMD3<Float>(Float(pixel.x), Float(pixel.y),
                                          Float(pixel.z)) / 255
                let misses = [
                    sphere.color(direction),
                    sphere.color(error.transpose * direction),
                ].map { simd_reduce_max(simd_abs(actual - $0)) }
                if misses.min() ?? 1 > 0.07 { doubled += 1 }
                total += 1
            }
        }
        let fraction = Float(doubled) / Float(total)
        print("Doubled fraction:", fraction)
        #expect(fraction < 0.08)
    }

    @Test func refusesToStitchNothing() async {
        await #expect(throws: StitchError.self) {
            try await PanoramaStitcher().stitch([], centerLongitude: 0)
        }
    }

    @Test func uncoveredAreasStayTransparent() async throws {
        let sphere = SyntheticSphere()
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shot = try sphere.shot(
            rotation: .portraitCamera(longitude: 0, latitude: 0),
            targetID: 0,
            in: directory
        )
        var stitcher = PanoramaStitcher()
        stitcher.outputWidth = 512
        let result = try await stitcher.stitch([shot], centerLongitude: 0)

        #expect(result[256, 128].w == 255)
        // Behind, above, and below the single photo.
        for (x, y) in [(0, 128), (256, 0), (256, 255)] {
            #expect(result[x, y] == SIMD4(0, 0, 0, 0))
        }

        // The saved file keeps the transparency.
        let url = try result.writePanorama(in: directory)
        #expect(url.pathExtension == "png")
        let saved = try RGBAImage(contentsOf: url, width: 512, height: 256)
        #expect(saved[0, 128].w == 0)
        #expect(saved[256, 128].w == 255)
        #expect(try projectionType(of: url) == "equirectangular")
    }

    @Test func completePanoramaIsSavedAsPNG() throws {
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pixels = [UInt8](repeating: 255, count: 64 * 32 * 4)
        let image = RGBAImage(width: 64, height: 32, pixels: pixels)

        let url = try image.writePanorama(in: directory)

        #expect(url.pathExtension == "png")
        #expect(try projectionType(of: url) == "equirectangular")
    }

    private func projectionType(of url: URL) throws -> String? {
        let source = try #require(
            CGImageSourceCreateWithURL(url as CFURL, nil)
        )
        let metadata = try #require(
            CGImageSourceCopyMetadataAtIndex(source, 0, nil)
        )
        return CGImageMetadataCopyStringValueWithPath(
            metadata, nil, "GPano:ProjectionType" as CFString
        ) as String?
    }
}
