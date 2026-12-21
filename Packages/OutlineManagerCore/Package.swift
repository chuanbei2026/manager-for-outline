// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OutlineManagerCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OutlineManagerCore", targets: ["OutlineManagerCore"]),
    ],
    targets: [
        .target(name: "OutlineManagerCore"),
        .testTarget(
            name: "OutlineManagerCoreTests",
            dependencies: ["OutlineManagerCore"]
        ),
    ]
)
