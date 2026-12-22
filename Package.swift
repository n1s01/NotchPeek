// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NotchPeek",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NotchPeek",
            path: "Sources/NotchPeek",
            linkerSettings: [
                .unsafeFlags(["-F/System/Library/PrivateFrameworks", "-framework", "SkyLight"])
            ]
        )
    ]
)
