// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MenuBarSpike",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MenuBarSpike",
            path: "Sources/MenuBarSpike"
        )
    ]
)
