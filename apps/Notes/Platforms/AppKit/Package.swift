// swift-tools-version:6.4
import PackageDescription

// The AppKit head builds Notes with its AppKit trait and brings the host through StateUIHead.
let package = Package(
    name: "NotesAppKit",
    platforms: [.macOS("26.4")],
    dependencies: [
        .package(name: "NotesUI", path: "../..", traits: ["AppKit"]),
        .package(name: "StateUIRoot", path: "../../../.."),
        .package(name: "StateUIHead", path: "../../../../lib/StateUI.Head", traits: ["AppKit"]),
    ],
    targets: [
        .executableTarget(
            name: "NotesAppKit",
            dependencies: [
                .product(name: "NotesUI", package: "NotesUI"),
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
