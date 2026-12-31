// swift-tools-version:6.4
import PackageDescription

// Aura's Android head: the library Android loads. It builds the application, ../.., with the trait Android,
// which defines the application's `#if ANDROID`, and brings the host through StateUIHead; it imports StateUI and the
// host by name.
let package = Package(
    name: "AuraAndroid",
    products: [.library(name: "AuraAndroid", type: .dynamic, targets: ["AuraAndroid"])],
    dependencies: [
        .package(name: "AuraUI", path: "../..", traits: ["Android"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["Android"]),
    ],
    targets: [
        .target(
            name: "AuraAndroid",
            dependencies: [
                .product(name: "AuraUI", package: "AuraUI"),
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
