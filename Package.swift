// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SquatBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "SquatBarCore",
            targets: ["SquatBarCore"]
        ),
        .executable(
            name: "SquatBar",
            targets: ["SquatBar"]
        )
    ],
    targets: [
        .target(
            name: "SquatBarCore",
            dependencies: []
        ),
        .executableTarget(
            name: "SquatBar",
            dependencies: ["SquatBarCore"],
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "SquatBarCoreTests",
            dependencies: ["SquatBarCore"]
        )
    ]
)
