// swift-tools-version:6.4
import PackageDescription

// A separate package is deliberate, as AppKit's is: a sibling host package makes SwiftPM link the one dynamic
// StateUI runtime into the application instead of copying StateUI's object files into a second library.
let package = Package(
    name: "StateUIUIKit",
    platforms: [.iOS("26.4"), .macOS("26.4")],
    products: [
        .library(name: "StateUIUIKit", type: .dynamic, targets: ["StateUIUIKit"]),
    ],
    dependencies: [
        .package(name: "StateUIRoot", path: "../../.."),
        .package(name: "StateUIHost", path: "../StateUI.Host"),
        .package(name: "StateUIApple", path: "../StateUI.Apple"),
    ],
    targets: [
        .target(
            name: "StateUIUIKit",
            dependencies: [.product(name: "StateUIFoundation", package: "StateUIRoot"), .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHost", package: "StateUIHost"),
                .product(name: "StateUIApple", package: "StateUIApple")],
            path: "Sources",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")],
            linkerSettings: [.linkedFramework("UIKit", .when(platforms: [.iOS]))]
        ),
    ]
)
