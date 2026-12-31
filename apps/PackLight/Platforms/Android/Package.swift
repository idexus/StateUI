// swift-tools-version:6.4
import PackageDescription

// PackLight's Android head: the library Android loads. It builds the application, ../.., with the trait Android,
// which defines the application's `#if ANDROID`, and brings the host through StateUIHead; it imports StateUI and the
// host by name.
let package = Package(
    name: "PackLightAndroid",
    products: [.library(name: "PackLightAndroid", type: .dynamic, targets: ["PackLightAndroid"])],
    dependencies: [
        .package(name: "PackLightUI", path: "../..", traits: ["Android"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["Android"]),
    ],
    targets: [
        .target(
            name: "PackLightAndroid",
            dependencies: [
                .product(name: "PackLightUI", package: "PackLightUI"),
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
