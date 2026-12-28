// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Resizer",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Resizer",
            path: "Sources/Resizer"
        ),
        .testTarget(
            name: "ResizerTests",
            dependencies: ["Resizer"],
            path: "Tests/ResizerTests"
        ),
    ],
    // For the whole package: Xcode 16 fails to build a universal app when it is
    // set per target.
    swiftLanguageModes: [.v5]
)
