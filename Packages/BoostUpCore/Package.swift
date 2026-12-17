// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BoostUpCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "BoostUpCore",
            targets: ["BoostUpCore"]
        )
    ],
    targets: [
        .target(
            name: "BoostUpCore",
            path: "Sources/BoostUpCore"
        ),
        .executableTarget(
            name: "BoostUpCoreVerifier",
            dependencies: ["BoostUpCore"],
            path: "Sources/BoostUpCoreVerifier"
        ),
        .testTarget(
            name: "BoostUpCoreTests",
            dependencies: ["BoostUpCore"],
            path: "Tests/BoostUpCoreTests"
        )
    ]
)
