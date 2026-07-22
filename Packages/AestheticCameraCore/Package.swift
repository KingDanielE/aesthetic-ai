// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AestheticCameraCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v14)
    ],
    products: [
        .library(name: "AestheticCameraCore", targets: ["AestheticCameraCore"])
    ],
    targets: [
        .target(name: "AestheticCameraCore"),
        .testTarget(
            name: "AestheticCameraCoreTests",
            dependencies: ["AestheticCameraCore"]
        )
    ]
)
