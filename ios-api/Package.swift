// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TomatoAPI",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "TomatoAPI", targets: ["TomatoAPI"])],
    targets: [
        .target(name: "TomatoAPI"),
        .testTarget(name: "TomatoAPITests", dependencies: ["TomatoAPI"], resources: [.process("Fixtures")])
    ]
)
