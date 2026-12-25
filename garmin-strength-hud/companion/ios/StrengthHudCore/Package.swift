// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StrengthHudCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "StrengthHudCore",
            targets: ["StrengthHudCore"]
        )
    ],
    targets: [
        .target(
            name: "StrengthHudCore",
            path: "Sources/StrengthHudCore"
        ),
        .testTarget(
            name: "StrengthHudCoreTests",
            dependencies: ["StrengthHudCore"],
            path: "Tests/StrengthHudCoreTests"
        )
    ]
)
