// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StayLit",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "StayLitCore", targets: ["StayLitCore"]),
        .executable(name: "StayLit", targets: ["StayLit"])
    ],
    targets: [
        .target(
            name: "StayLitCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "StayLit",
            dependencies: ["StayLitCore"]
        ),
        .testTarget(
            name: "StayLitCoreTests",
            dependencies: ["StayLitCore"]
        ),
        .testTarget(
            name: "StayLitTests",
            dependencies: ["StayLit", "StayLitCore"]
        )
    ]
)
