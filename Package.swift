// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Resizer",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Resizer",
            path: "Sources/Resizer",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
