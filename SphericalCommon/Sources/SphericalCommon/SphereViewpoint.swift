/// Where the sphere is looked at from.
public nonisolated enum SphereViewpoint: CaseIterable, Sendable {
    case outside
    case inside

    public var title: String {
        switch self {
        case .outside: "Outside"
        case .inside: "Inside"
        }
    }
}
