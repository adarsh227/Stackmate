// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GameCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
        .library(name: "GameSave", targets: ["GameSave"])
    ],
    targets: [
        .target(name: "GameCore"),
        .target(name: "GameSave", dependencies: ["GameCore"]),
        // Self-play report for tuning difficulty: swift run -c release balance
        .executableTarget(name: "balance", dependencies: ["GameCore"]),
        .testTarget(name: "GameCoreTests", dependencies: ["GameCore"]),
        .testTarget(name: "GameSaveTests", dependencies: ["GameSave", "GameCore"])
    ]
)
