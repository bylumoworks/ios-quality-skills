// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "LumoIOSLab",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "LabCore", targets: ["LabCore"])],
    targets: [.target(name: "LabCore"), .testTarget(name: "LabCoreTests", dependencies: ["LabCore"])]
)
