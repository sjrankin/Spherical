import SphericalCommon

/// How the image is shown.
nonisolated enum ViewMode: CaseIterable, Sendable {
    case outside
    case inside
    case flat

    var title: String {
        switch self {
        case .outside: "Outside"
        case .inside: "Inside"
        case .flat: "Flat"
        }
    }

    /// Where the sphere is seen from, or nil when there is no sphere.
    var viewpoint: SphereViewpoint? {
        switch self {
        case .outside: .outside
        case .inside: .inside
        case .flat: nil
        }
    }
}
