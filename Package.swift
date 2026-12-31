// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AirPortExpress",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .library(name: "AirPortCore", targets: ["AirPortCore"]),
        .executable(name: "AirPortExpressApp", targets: ["AirPortExpressApp"]),
        .executable(name: "AirPortWebServer", targets: ["AirPortWebServer"]),
        .executable(name: "AirPortCLI", targets: ["AirPortCLI"])
    ],
    targets: [
        .target(
            name: "AirPortCore",
            path: "Sources/AirPortCore"
        ),
        .executableTarget(
            name: "AirPortExpressApp",
            dependencies: ["AirPortCore"],
            path: "Sources/AirPortExpressApp"
        ),
        .executableTarget(
            name: "AirPortWebServer",
            dependencies: ["AirPortCore"],
            path: "Sources/AirPortWebServer"
        ),
        .executableTarget(
            name: "AirPortCLI",
            dependencies: ["AirPortCore"],
            path: "Sources/AirPortCLI"
        ),
        .testTarget(
            name: "AirPortCoreTests",
            dependencies: ["AirPortCore"],
            path: "Tests/AirPortCoreTests"
        ),
        .testTarget(
            name: "AirPortWebServerTests",
            dependencies: ["AirPortCore", "AirPortWebServer"],
            path: "Tests/AirPortWebServerTests"
        )
    ]
)
