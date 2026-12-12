// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Marasco",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MarascoCore", targets: ["MarascoCore"]),
        .executable(name: "marasco", targets: ["marasco-cli"]),
    ],
    targets: [
        .target(name: "MarascoCore"),
        .executableTarget(name: "marasco-cli", dependencies: ["MarascoCore"]),
        .executableTarget(name: "marasco-launcher", dependencies: ["MarascoCore"]),
        .executableTarget(name: "marasco-app", dependencies: ["MarascoCore"]),
        .testTarget(name: "MarascoCoreTests", dependencies: ["MarascoCore"]),
    ]
)
