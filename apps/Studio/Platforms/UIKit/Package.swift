// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "StudioUIKit",
    platforms: [.iOS("26.4")],
    dependencies: [
        .package(name: "StudioUI", path: "../..", traits: ["UIKit"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["UIKit"]),
    ],
    targets: [
        .executableTarget(
            name: "StudioUIKit",
            dependencies: [
                .product(name: "StudioUI", package: "StudioUI"),
                .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHead", package: "StateUIHead"),
            ],
            path: ".", exclude: ["Package.swift", "Info.plist"],
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
