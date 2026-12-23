// swift-tools-version:6.4
import PackageDescription

// The Gallery's models: a package that has never heard of an interface, as an application's own server shares one. It
// takes StateUI's days, times and zone names by the product that holds nothing else, and builds no renderer.
// Swift Build shares a module two products hold on every platform but Windows, where the application's one copy stands in
// StateUI's library, so there the models take it from that.
let sharingModules: [Platform] = [.macOS, .macCatalyst, .iOS, .linux, .android, .wasi]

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
                .product(name: "StateUI", package: "StateUIRoot", condition: .when(platforms: [.windows])),
            ],
            path: "Sources", swiftSettings: [.enableUpcomingFeature("MemberImportVisibility")]),
    ]
)
