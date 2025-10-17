// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "EndlessList",
    platforms: [
        .iOS(.v16), .visionOS(.v2), .macOS(.v11)
    ],
    products: [
        .library(
            name: "EndlessList",
            targets: ["EndlessList"]
        ),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "EndlessList"
        ),
        .testTarget(
            name: "EndlessListTests",
            dependencies: ["EndlessList"]
        ),
    ]
)
