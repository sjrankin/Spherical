// swift-tools-version: 6.2
import PackageDescription

let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "SphericalCommon",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SphericalCommon", targets: ["SphericalCommon"]),
    ],
    targets: [
        .target(name: "SphericalCommon", swiftSettings: settings),
        .testTarget(
            name: "SphericalCommonTests",
            dependencies: ["SphericalCommon"],
            swiftSettings: settings
        ),
    ]
)
