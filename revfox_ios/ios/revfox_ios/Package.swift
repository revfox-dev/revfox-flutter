// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "revfox_ios",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "revfox-ios", targets: ["revfox_ios"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/revfox-dev/revfox-ios.git", from: "0.1.0"),
    ],
    targets: [
        .target(
            name: "revfox_ios",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "RevFox", package: "revfox-ios"),
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
