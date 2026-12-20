// swift-tools-version: 6.4

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ApproachableConcurrency"),
    .defaultIsolation(MainActor.self),
]

let package = Package(
    name: "TopBarKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "TopBarKit", targets: ["TopBarKit"]),
        .library(name: "TopBarKitBuiltins", targets: ["TopBarKitBuiltins"]),
    ],
    targets: [
        .target(
            name: "TopBarKit",
            dependencies: ["SkyLightBridge"],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "TopBarKitBuiltins",
            swiftSettings: swiftSettings
        ),
        .target(
            name: "SkyLightBridge",
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "TopBarKitTests",
            dependencies: ["TopBarKit", "SkyLightBridge"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "SkyLightBridgeTests",
            dependencies: ["SkyLightBridge"],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "Minimal",
            dependencies: ["TopBarKit"],
            path: "Examples/Minimal"
        ),
        .executableTarget(
            name: "SystemStatus",
            dependencies: ["TopBarKit", "TopBarKitBuiltins"],
            path: "Examples/SystemStatus"
        ),
    ]
)
