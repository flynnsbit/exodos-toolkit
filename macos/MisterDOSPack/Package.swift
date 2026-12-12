// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MisterDOSPack",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MisterDOSPack", targets: ["MisterDOSPack"]),
    ],
    targets: [
        .executableTarget(name: "MisterDOSPack"),
    ]
)
