// swift-tools-version:6.4
import PackageDescription

let sharingModules: [Platform] = [.macOS, .macCatalyst, .iOS, .linux, .android, .wasi]

let package = Package(
    name: "CapacityKit",
    platforms: [.macOS("26.4"), .iOS("26.4"), .macCatalyst("26.4")],
    products: [.library(name: "CapacityKit", targets: ["CapacityKit"])],
    dependencies: [
        .package(name: "StateUIRoot", path: "../../.."),
        .package(name: "StateUITesting", path: "../../../lib/StateUI/StateUI.Testing"),
    ],
    targets: [
        .target(
            name: "CapacityKit",
            dependencies: [
                .product(name: "StateUIFoundation", package: "StateUIRoot", condition: .when(platforms: sharingModules)),
                .product(name: "StateUI", package: "StateUIRoot",
                         condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .linux, .windows, .android])),
                .product(name: "StateUIStatic", package: "StateUIRoot", condition: .when(platforms: [.wasi])),
            ],
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]),
        .testTarget(
            name: "CapacityKitTests",
            dependencies: [
                "CapacityKit",
                .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUITesting", package: "StateUITesting"),
            ]),

    ]
)
