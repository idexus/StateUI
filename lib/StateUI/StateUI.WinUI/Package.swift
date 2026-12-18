// swift-tools-version:6.4
import PackageDescription

// The WinUI 3 host: Swift in the application's process, reading the typed
// patch and calling WinUI through a C++/WinRT relay behind a C ABI. A sibling
// package, as the AppKit and Android Views hosts are, so the one dynamic
// StateUI runtime is linked into the application rather than copied into a
// second library in the same process. It builds on Windows alone:
// the stateui tool generates the C++/WinRT projection the relay includes, into
// .projection/, and lays the Windows App SDK beside what is built.
let precompiled = Context.environment["STATEUI_WINUI_PCH"].map { [CXXSetting.unsafeFlags(["-include-pch", $0])] } ?? []

let package = Package(
    name: "StateUIWinUI",
    products: [
        .library(name: "StateUIWinUI", type: .dynamic, targets: ["StateUIWinUI"]),
    ],
    dependencies: [
        .package(name: "StateUIRoot", path: "../../.."),
        .package(name: "StateUIHost", path: "../StateUI.Host"),
    ],
    targets: [
        // The relay: WinUI's subclasses, its events, the doorbell's post and the
        // frame clock, behind the C functions its header declares - exported from
        // the host's library, which the tests (Testing) call them in.
        .target(
            name: "CStateUIWinUI",
            path: "Sources/CStateUIWinUI",
            // Design: docs/design/platforms/winui/relay.md#the-compiler-the-library-expects
            cxxSettings: [
                .headerSearchPath("../../.projection"), .define("STATEUI_WINUI_RELAY"),
                .define("_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH"),
            ] + precompiled,
            // An SVG is handed to WinUI from memory; a zone's offset is ICU's, and the kept values stand in the
            // user's local data; a canvas draws with Direct2D and DirectWrite on a Direct3D device.
            linkerSettings: [
                .linkedLibrary("shcore"), .linkedLibrary("shlwapi"), .linkedLibrary("icu"), .linkedLibrary("shell32"),
                .linkedLibrary("ole32"), .linkedLibrary("d2d1"), .linkedLibrary("d3d11"), .linkedLibrary("dwrite"),
            ]
        ),
        .target(
            name: "StateUIWinUI",
            dependencies: ["CStateUIWinUI", .product(name: "StateUI", package: "StateUIRoot"),
                .product(name: "StateUIHost", package: "StateUIHost")],
            path: "Sources/StateUIWinUI",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
    ],
    cxxLanguageStandard: .cxx20
)
