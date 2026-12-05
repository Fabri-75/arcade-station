// swift-tools-version:5.3
// ARCADE STATION — app nativa macOS (AppKit), target minimo macOS 10.15 Catalina.
import PackageDescription

let package = Package(
    name: "ArcadeStation",
    platforms: [.macOS(.v10_15)],
    targets: [
        .target(
            name: "ArcadeStation",
            path: "Sources/ArcadeStation"
        )
    ]
)
