// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MeowType",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "MeowType",
            path: "Sources/MeowType"
        ),
        .testTarget(
            name: "MeowTypeTests",
            dependencies: ["MeowType"],
            path: "Tests/MeowTypeTests"
        )
    ]
)
