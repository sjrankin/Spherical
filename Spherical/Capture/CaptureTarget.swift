import SphericalCommon
/// One photo the user needs to take. Angles are in radians, with yaw
/// measured from the direction the panorama was started in.
nonisolated struct CaptureTarget: Identifiable, Sendable, Equatable {
    let id: Int
    let yaw: Float
    let pitch: Float

    var isPole: Bool {
        abs(pitch) > Float(80).degreesAsRadians
    }
}
