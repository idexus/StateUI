// swift-tools-version:6.4
import PackageDescription

// Aura's GTK head: the program GTK runs. It builds the application, ../.., with the trait GTK, which defines
// the application's `#if GTK`, and brings the host through StateUIHead; it imports StateUI and the host by name.
let package = Package(
    name: "AuraGTK",
    dependencies: [
        .package(name: "AuraUI", path: "../..", traits: ["GTK"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["GTK"]),
    ],
    targets: [
        .executableTarget(
            name: "AuraGTK",
            dependencies: [
                .product(name: "AuraUI", package: "AuraUI"),
                .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHead", package: "StateUIHead"),
            ],
            path: ".", exclude: ["Package.swift"],
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"), .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
