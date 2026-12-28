// swift-tools-version:6.4
import PackageDescription

// The Gallery uses the model types carried by StateUI on Apple and Windows.
// Design: docs/design/foundation/c-library.md#one-copy-in-a-process
let sharingModules: [Platform] = [.linux, .android, .wasi]

let package = Package(
    name: "GalleryModels",
    // StateUI's floor, which a package depending on it cannot go below.
    platforms: [
        .iOS("26.4"),
        .macCatalyst("26.4"),
        .macOS("26.4"),
    ],
    products: [
        .library(name: "GalleryModels", targets: ["GalleryModels"]),
    ],
    dependencies: [
        .package(name: "StateUIRoot", path: "../../.."),
    ],
    targets: [
        .target(
            name: "GalleryModels",
            dependencies: [
                .product(name: "StateUIFoundation", package: "StateUIRoot", condition: .when(platforms: sharingModules)),
                .product(name: "StateUI", package: "StateUIRoot", condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .windows])),
            ],
            path: "Sources", swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]),
    ]
)
