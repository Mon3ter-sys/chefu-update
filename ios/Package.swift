// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PlateCore",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "PlateCore", targets: ["PlateCore"])
    ],
    targets: [
        // C 核心：平台无关的算法逻辑，Android(iOS) 共用同一份源码
        .target(
            name: "PlateCoreC",
            path: "Sources/PlateCoreC"
        ),
        // Swift 门面：给 iOS 界面层调用
        .target(
            name: "PlateCore",
            dependencies: ["PlateCoreC"],
            path: "Sources/PlateCore"
        ),
        .testTarget(
            name: "PlateCoreTests",
            dependencies: ["PlateCore"],
            path: "Tests/PlateCoreTests"
        )
    ]
)