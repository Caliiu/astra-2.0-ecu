// swift-tools-version: 6.0
// AstraECU — xtool SwiftPM project (iOS 17+, sem .xcodeproj)
// Build/run: xtool dev  (ver ios/AstraECU/README.md)

import PackageDescription

let package = Package(
    name: "AstraECU",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "AstraECU",
            targets: ["AstraECU"]
        ),
    ],
    targets: [
        .target(
            name: "AstraECU",
            path: "Sources/AstraECU"
        ),
    ]
)
