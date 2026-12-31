// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "StudioWeb",
    dependencies: [
        .package(name: "StudioUI", path: "../..", traits: ["Web"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["Web"]),
    ],
    targets: [
        .executableTarget(
            name: "StudioWeb",
            dependencies: [
                .product(name: "StudioUI", package: "StudioUI"),
                .product(name: "StateUIStatic", package: "StateUIRoot"),
                .product(name: "StateUIHead", package: "StateUIHead"),
            ],
            path: ".", exclude: ["Package.swift"],
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
