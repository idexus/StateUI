// swift-tools-version:6.4
import PackageDescription

// Aura's WinUI head: the program WinUI runs. It builds the application, ../.., with the trait WinUI, which
// defines the application's `#if WINUI`, and brings the host through StateUIHead; it imports StateUI and the host by
// name.
let package = Package(
    name: "AuraWinUI",
    dependencies: [
        .package(name: "AuraUI", path: "../..", traits: ["WinUI"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["WinUI"]),
    ],
    targets: [
        .executableTarget(
            name: "AuraWinUI",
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
