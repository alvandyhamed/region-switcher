// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "RegionSwitcher",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "RegionSwitcher",
            path: "Sources/RegionSwitcher"
        )
    ],
    swiftLanguageModes: [.v5]
)
