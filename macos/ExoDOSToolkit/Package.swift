// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExoDOSToolkit",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ExoDOSToolkit", targets: ["ExoDOSToolkit"]),
    ],
    targets: [
        .executableTarget(name: "ExoDOSToolkit"),
    ]
)
