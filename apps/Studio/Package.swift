// swift-tools-version:6.4
import PackageDescription

let hosts = ["AppKit", "UIKit", "Android", "WinUI", "GTK", "Web"]

let settings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
] + hosts.map { .define($0.uppercased(), .when(traits: [$0])) }

let dynamicLinking: [Platform] = [.macOS, .macCatalyst, .iOS, .linux, .windows, .android]

let package = Package(
    name: "StudioUI",
    platforms: [
        .iOS("26.4"),
        .macCatalyst("26.4"),
        .macOS("26.4"),
    ],
    products: [
        .library(name: "StudioUI", targets: ["StudioUI"]),
    ],
    traits: Set(hosts.map { Trait(name: $0) }),
    dependencies: [
        .package(name: "StateUIRoot", path: "../.."),
        .package(name: "StateUITesting", path: "../../lib/StateUI/StateUI.Testing"),
    ],
    targets: [
        .target(
            name: "StudioUI",
            dependencies: [
                .product(name: "StateUI", package: "StateUIRoot", condition: .when(platforms: dynamicLinking)),
                .product(name: "StateUIStatic", package: "StateUIRoot", condition: .when(platforms: [.wasi])),
            ],
            path: "Sources", swiftSettings: settings),
        .testTarget(
            name: "StudioTests",
            dependencies: ["StudioUI", .product(name: "StateUITesting", package: "StateUITesting")],
            path: "Tests", swiftSettings: settings),
    ]
)
