import Testing
@testable import Spherical

struct CroppingTests {
    /// A clear image with opaque blocks, each pixel marked with its column.
    private func image(columns: [Range<Int>], rows: Range<Int>) -> RGBAImage {
        var image = RGBAImage(width: 20, height: 10)
        for range in columns {
            for x in range {
                for y in rows {
                    image[x, y] = SIMD4(UInt8(x), 0, 0, 255)
                }
            }
        }
        return image
    }

    @Test func cropsToWhatWasCovered() throws {
        let cropped = try #require(
            image(columns: [9..<17], rows: 3..<7).croppedToContent()
        )
        #expect(cropped.width == 8)
        #expect(cropped.height == 4)
        #expect(cropped[0, 0].x == 9)
        #expect(cropped[7, 3].x == 16)
        #expect(!cropped.hasTransparency)
    }

    @Test func joinsContentAcrossTheSideEdges() throws {
        let cropped = try #require(
            image(columns: [0..<3, 17..<20], rows: 0..<10).croppedToContent()
        )
        #expect(cropped.width == 6)
        #expect((0..<6).map { cropped[$0, 0].x } == [17, 18, 19, 0, 1, 2])
    }

    @Test func completeImageIsNotCropped() {
        let full = image(columns: [0..<20], rows: 0..<10)
        #expect(full.croppedToContent() == nil)
    }

    @Test func emptyImageIsNotCropped() {
        #expect(RGBAImage(width: 4, height: 2).croppedToContent() == nil)
    }
}
