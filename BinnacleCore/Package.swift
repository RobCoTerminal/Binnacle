// swift-tools-version:5.9
import PackageDescription

// Platform-free logic for Binnacle: geometry, pub ranking, the logbook's rules,
// ranks and pins. No UIKit, SwiftUI or CoreLocation in here, so it builds and
// tests on any machine with a Swift toolchain, including Linux CI.
let package = Package(
    name: "BinnacleCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BinnacleCore", targets: ["BinnacleCore"]),
    ],
    targets: [
        .target(name: "BinnacleCore"),
        .testTarget(name: "BinnacleCoreTests", dependencies: ["BinnacleCore"]),
    ]
)
