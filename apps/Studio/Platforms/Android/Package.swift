// swift-tools-version:6.4
import PackageDescription

let package = Package(
    name: "StudioAndroid",
    products: [.library(name: "StudioAndroid", type: .dynamic, targets: ["StudioAndroid"])],
    dependencies: [
        .package(name: "StudioUI", path: "../..", traits: ["Android"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["Android"]),
    ],
    targets: [
        .target(
            name: "StudioAndroid",
            dependencies: [
                .product(name: "StudioUI", package: "StudioUI"),
                .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHead", package: "StateUIHead"),
            ],
            path: "Swift",
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
