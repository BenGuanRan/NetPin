// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "NetPin",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "NetPin", targets: ["NetPin"])
    ],
    targets: [
        .executableTarget(
            name: "NetPin",
            path: "Sources/NetPin"
        )
    ]
)
