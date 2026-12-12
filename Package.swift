// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mahzen",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MahzenCore", targets: ["MahzenCore"]),
    ],
    targets: [
        .target(name: "MahzenCore"),
        .testTarget(name: "MahzenCoreTests", dependencies: ["MahzenCore"]),
    ]
)
