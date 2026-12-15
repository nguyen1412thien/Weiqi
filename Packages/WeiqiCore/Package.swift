// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "WeiqiCore",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "WeiqiCore", targets: ["WeiqiCore"])
    ],
    targets: [
        .target(name: "WeiqiCore", exclude: ["Rules/.gitkeep"])
    ]
)
