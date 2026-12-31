// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "StudioGTK",
    dependencies: [
        .package(name: "StudioUI", path: "../..", traits: ["GTK"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["GTK"]),
    ],
    targets: [
        .executableTarget(
            name: "StudioGTK",
            dependencies: [
                .product(name: "StudioUI", package: "StudioUI"),
                .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHead", package: "StateUIHead"),
            ],
            path: ".", exclude: ["Package.swift", "link-schemes"],
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
