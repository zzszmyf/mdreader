// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MDReader",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MDReader", targets: ["MDReader"]),
        .library(name: "MDReaderCore", targets: ["MDReaderCore"]),
    ],
    dependencies: [
        // Pinned so the reading experience does not change under us.
        .package(
            url: "https://github.com/LiYanan2004/MarkdownView.git",
            revision: "bc8f5fbcb068426b7029da51522ff0124b66ac89"
        ),
    ],
    targets: [
        .target(
            name: "MDReaderCore",
            path: "Sources/MDReaderCore"
        ),
        .executableTarget(
            name: "MDReader",
            dependencies: [
                "MDReaderCore",
                .product(name: "MarkdownView", package: "MarkdownView"),
            ],
            path: "Sources/MDReader"
        ),
        .testTarget(
            name: "MDReaderCoreTests",
            dependencies: ["MDReaderCore"],
            path: "Tests/MDReaderCoreTests"
        ),
    ]
)
