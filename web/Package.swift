// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AstralWeb",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../ios/AstralKit")],
    targets: [
        .executableTarget(
            name: "BirthChart",
            dependencies: [.product(name: "AstralEngine", package: "AstralKit")]
        )
    ]
)
