import Foundation
import Photos
import SphericalCommon
import simd
import Testing
@testable import Spherical

struct ShootTests {
    @Test func savedShootReadsBack() throws {
        let directory = try temporaryTestDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let shot = CapturedShot(
            targetID: 7,
            imageURL: directory.appending(path: "a.jpg"),
            intrinsics: SyntheticSphere().intrinsics,
            rotation: .portraitCamera(longitude: 1, latitude: 0.5)
        )

        try Shoot(shots: [shot], centerLongitude: 0.25).write(to: directory)
        let shoot = try Shoot(contentsOf: directory)
        let loaded = try #require(
            try shoot.capturedShots(in: directory).first
        )

        #expect(shoot.centerLongitude == 0.25)
        #expect(loaded.targetID == 7)
        #expect(loaded.imageURL.path() == shot.imageURL.path())
        #expect(loaded.intrinsics == shot.intrinsics)
        #expect(loaded.rotation == shot.rotation)
    }

    @Test func savedPanoramaIsNamedForTheTime() throws {
        let zone = try #require(TimeZone(identifier: "GMT"))
        let name = PHPhotoLibrary.panoramaFilename(
            at: Date(timeIntervalSince1970: 3_723),
            timeZone: zone
        )
        #expect(name == "Spherical_1970-01-01_01.02.03.png")
    }

    @Test func eachShootGetsItsOwnFolder() {
        let first = ShotStore.newShoot(at: Date(timeIntervalSince1970: 0))
        let second = ShotStore.newShoot(at: Date(timeIntervalSince1970: 1))
        #expect(first.directory != second.directory)
        #expect(first.directory.path().contains("Shoots"))
    }
}
