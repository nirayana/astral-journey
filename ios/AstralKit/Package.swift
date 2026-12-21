// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AstralKit",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "AstralEngine", targets: ["AstralEngine"]),
    ],
    dependencies: [
        // Planetary positions from NASA JPL's DE440, MIT licensed. The kernel it reads,
        // de440s.bsp (1849-2150), ships in Sources/AstralEngine/Resources.
        .package(url: "https://github.com/nirayana/nirayana-public.git", exact: "1.1.2"),
    ],
    targets: [
        .target(
            name: "AstralEngine",
            dependencies: [.product(name: "Nirayana", package: "nirayana-public")],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "AstralEngineTests",
            dependencies: ["AstralEngine"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
