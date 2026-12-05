// swift-tools-version:5.5
// ARCADE STATION — app nativa macOS (AppKit), target minimo macOS 10.15 Catalina.
import PackageDescription

let package = Package(
    name: "ArcadeStation",
    platforms: [.macOS(.v10_15)],
    targets: [
        .executableTarget(
            name: "ArcadeStation",
            path: "Sources/ArcadeStation"
        ),
        .testTarget(
            name: "ArcadeStationTests",
            dependencies: ["ArcadeStation"],
            path: "Tests/ArcadeStationTests"
        ),
    ]
)
