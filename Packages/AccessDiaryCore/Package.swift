// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AccessDiaryCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "AccessDiaryCore",
            targets: ["AccessDiaryCore"]
        )
    ],
    targets: [
        .target(
            name: "AccessDiaryCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "AccessDiaryCoreTests",
            dependencies: ["AccessDiaryCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
