// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mahzen",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MahzenCore", targets: ["MahzenCore"]),
        .executable(name: "mahzen", targets: ["mahzen-cli"]),
    ],
    targets: [
        .target(name: "MahzenCore"),
        .executableTarget(name: "mahzen-cli", dependencies: ["MahzenCore"]),
        .executableTarget(name: "mahzen-launcher", dependencies: ["MahzenCore"]),
        .executableTarget(name: "mahzen-app", dependencies: ["MahzenCore"]),
        .testTarget(name: "MahzenCoreTests", dependencies: ["MahzenCore"]),
    ]
)
