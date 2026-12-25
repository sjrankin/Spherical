import Foundation

/// Everything needed to stitch a shoot again.
nonisolated struct Shoot: Codable, Sendable {
    static let manifestName = "shoot.json"

    let centerLongitude: Float
    let shots: [ShootShot]

    init(shots: [CapturedShot], centerLongitude: Float) {
        self.centerLongitude = centerLongitude
        self.shots = shots.map(ShootShot.init)
    }

    init(contentsOf directory: URL) throws {
        let data = try Data(
            contentsOf: directory.appending(path: Self.manifestName)
        )
        self = try JSONDecoder().decode(Shoot.self, from: data)
    }

    func write(to directory: URL) throws {
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(self).write(
            to: directory.appending(path: Self.manifestName),
            options: .atomic
        )
    }

    func capturedShots(in directory: URL) throws -> [CapturedShot] {
        try shots.map { try $0.capturedShot(in: directory) }
    }
}
