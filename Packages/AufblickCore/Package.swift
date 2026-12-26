// swift-tools-version: 6.0
import PackageDescription

// Pure app logic. Imports Foundation only, so the tests also run on Linux (scripts/core-test.sh).
let package = Package(
    name: "AufblickCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "AufblickCore", targets: ["AufblickCore"])],
    targets: [
        .target(name: "AufblickCore"),
        .testTarget(name: "AufblickCoreTests", dependencies: ["AufblickCore"]),
    ]
)
