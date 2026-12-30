// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "backSweep",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "BackSweepCore"),
        .executableTarget(name: "BackSweep", dependencies: ["BackSweepCore"]),
        .testTarget(name: "BackSweepCoreTests", dependencies: ["BackSweepCore"], exclude: ["Fixtures"]),
    ]
)
