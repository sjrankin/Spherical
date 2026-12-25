import Foundation
import simd

/// What the sphere view is looking at. Both viewpoints share the point of
/// the image at the center of the screen, so switching keeps it in view.
public nonisolated struct SphereCamera: Sendable, Equatable {
    /// Distance from the sphere's center when outside.
    public static let distances: ClosedRange<Float> = 1.5...6
    /// Vertical field of view, in degrees, when inside.
    public static let fieldsOfView: ClosedRange<Float> = 30...100

    public var viewpoint = SphereViewpoint.outside
    public private(set) var longitude: Float = 0
    public private(set) var latitude: Float = 0
    public private(set) var distance: Float = 3
    public private(set) var fieldOfView: Float = 75

    public init() {}

    /// Moves the image to follow a pointer that moved by `translation`.
    public mutating func turn(by translation: CGSize) {
        // Inside, a narrower view turns more slowly.
        let speed: Float = viewpoint == .outside
            ? 0.008 : fieldOfView.degreesAsRadians / 700
        longitude -= Float(translation.width) * speed
        latitude = simd_clamp(latitude + Float(translation.height) * speed,
                              -.pi / 2, .pi / 2)
    }

    /// A magnification above 1 brings the image closer.
    public mutating func zoom(by magnification: CGFloat) {
        guard magnification > 0 else { return }
        let factor = Float(magnification)
        switch viewpoint {
        case .outside:
            distance = simd_clamp(distance / factor,
                                  Self.distances.lowerBound,
                                  Self.distances.upperBound)
        case .inside:
            fieldOfView = simd_clamp(fieldOfView / factor,
                                     Self.fieldsOfView.lowerBound,
                                     Self.fieldsOfView.upperBound)
        }
    }

    /// How to turn the sphere so the current point faces an outside viewer.
    public var globeOrientation: simd_quatf {
        simd_quatf(angle: latitude, axis: SIMD3(1, 0, 0))
            * simd_quatf(angle: -longitude, axis: SIMD3(0, 1, 0))
    }

    /// How to turn a camera at the center to look at the current point.
    public var lookOrientation: simd_quatf {
        simd_quatf(angle: -longitude, axis: SIMD3(0, 1, 0))
            * simd_quatf(angle: latitude, axis: SIMD3(1, 0, 0))
    }
}
