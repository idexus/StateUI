// swift-tools-version:6.4
import PackageDescription

let dependencies: [Target.Dependency] = [
    .product(name: "StudioUI", package: "StudioUI"),
    .product(name: "StateUI", package: "StateUIRoot"),
    .product(name: "StateUIHead", package: "StateUIHead"),
]
let settings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "StudioAppKit",
    platforms: [.macOS("26.4")],
    dependencies: [
        .package(name: "StudioUI", path: "../..", traits: ["AppKit"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHost", path: "../../../../lib/StateUI/StateUI.Host"),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["AppKit"]),
    ],
    targets: [
        .executableTarget(
            name: "StudioAppKit",
            dependencies: dependencies,
            path: ".", exclude: ["Package.swift", "Info.plist", "Tests"],
            swiftSettings: settings),
        .testTarget(
            name: "StudioNativeTests",
            dependencies: dependencies + [.product(name: "StateUIHost", package: "StateUIHost")],
            path: "Tests", swiftSettings: settings),
    ]
)
