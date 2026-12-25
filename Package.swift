// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NotchMonitor",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NotchMonitorCore",
            targets: ["NotchMonitorCore"]
        ),
        .library(
            name: "NotchMonitorCollectors",
            targets: ["NotchMonitorCollectors"]
        ),
        .library(
            name: "NotchMonitorUI",
            targets: ["NotchMonitorUI"]
        ),
        .executable(
            name: "NotchMonitor",
            targets: ["NotchMonitor"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "NotchMonitorCore",
            dependencies: [],
            path: "Sources/Core"
        ),
        .target(
            name: "NotchMonitorCollectors",
            dependencies: ["NotchMonitorCore"],
            path: "Sources/Collectors",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreGraphics")
            ]
        ),
        .target(
            name: "NotchMonitorUI",
            dependencies: ["NotchMonitorCore"],
            path: "Sources/UI"
        ),
        .executableTarget(
            name: "NotchMonitor",
            dependencies: [
                "NotchMonitorCore",
                "NotchMonitorCollectors",
                "NotchMonitorUI"
            ],
            path: "Sources/App"
        ),
        .testTarget(
            name: "CoreTests",
            dependencies: [
                "NotchMonitorCore",
                "NotchMonitorCollectors",
                "NotchMonitorUI"
            ],
            path: "Tests/CoreTests"
        )
    ]
)
