// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "WeiqiCore",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "WeiqiCore", targets: ["WeiqiCore"])
    ],
    targets: [
        .target(
            name: "OGSScoreEstimator",
            exclude: ["UPSTREAM.md", "upstream/Goban.cc"],
            sources: ["upstream/jsbindings.cc"],
            cxxSettings: [.define("EMSCRIPTEN"), .define("USE_THREADS", to: "1")]
        ),
        .target(
            name: "WeiqiCore",
            dependencies: ["OGSScoreEstimator"],
            exclude: ["Rules/.gitkeep"],
            resources: [.copy("Resources/OGSScoreEstimator-LICENSE.txt")]
        )
    ],
    cxxLanguageStandard: .cxx17
)
