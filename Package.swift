// swift-tools-version:6.4
import PackageDescription

// The StateUI library.
//
// A self-contained Swift package: it knows nothing about any particular
// application, which is what allows it to be published and consumed on its own.
// An app provides its UI in a separate module that DEPENDS on this one - see
// apps/Gallery/Sources/ in this repository for an example.
//
// AT THE REPOSITORY ROOT, which is not a matter of taste: SwiftPM reads a
// package's manifest from the root of the checkout and nowhere else, so this is
// the one place it can sit if anybody is to write
//
//     .package(url: "https://github.com/idexus/StateUI.git", exact: "0.9.0")
//
// The code stays under lib/StateUI/ regardless, which is what the paths below
// say. Native host packages remain siblings so their platform dependencies do
// not enter the cross-platform core.
//
// Sources are never listed: SwiftPM globs the target's path, and every build
// of the library goes through SwiftPM. A new .swift file is picked up by itself.
let package = Package(
    name: "StateUI",
    // iOS 26.4, Mac Catalyst 26.4 and macOS 26.4: the oldest releases whose Swift runtime StateUI runs on, built
    // and tested with Xcode 27.
    // Design: docs/design/core/concurrency.md#the-floor
    platforms: [
        .iOS("26.4"),
        .macCatalyst("26.4"),
        .macOS("26.4"),
    ],
    products: [
        // StateUIFoundation travels in the same library: the basics StateUI and an
        // application build on, one copy in a process. Dynamic, so a process holds one
        // StateUI runtime however many libraries link it; WebAssembly links no library
        // dynamically, so a dependency names StateUIStatic for `.wasi` alone.
        .library(name: "StateUI", type: .dynamic, targets: ["StateUI", "StateUIFoundation"]),
        .library(name: "StateUIStatic", type: .static, targets: ["StateUI", "StateUIFoundation"]),
        // The model's days, times and zone names, and the platform's C library, for a package with no interface.
        // An application with one has them through StateUI, the same types.
        // Design: docs/design/foundation/c-library.md#one-copy-in-a-process
        .library(name: "StateUIFoundation", targets: ["StateUIFoundation"]),
    ],
    // NO DEPENDENCIES, and it is worth a sentence: everything here is this
    // library's own code - state, the differ, the typed boundary, the views. A class's
    // properties are state by wearing `@State`, which is a property wrapper
    // like the one a view uses and needs no compiler plugin, so a cold build
    // compiles this package and nothing else.
    targets: [
        // path: "lib/StateUI/Core/Sources" rather than the default
        // Sources/StateUI/.
        //
        // SwiftPM looks for Sources/<TargetName>/ unless told otherwise. The
        // code stays under lib/, and stating the path lets the manifest remain
        // at the repository root without moving the sources.
        //
        // NonisolatedNonsendingByDefault (SE-0461) is the reason for
        // swiftSettings, and it is set wherever Swift is compiled here - in every
        // manifest of the repository. Without it a plain `async`
        // function runs on Swift's cooperative pool whoever calls it, so a
        // handler awaiting one resumes away from its caller's executor. The library's
        // own async functions are MainActor's; the flag is what keeps on the caller's
        // executor the functions an APPLICATION writes, which no annotation of ours
        // can reach. It becomes the default in Swift 7.
        .target(
            name: "StateUI",
            dependencies: ["StateUIFoundation"],
            path: "lib/StateUI/Core/Sources",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
        // The basics beneath StateUI that need no interface: the platform's C
        // library behind one import, and what is built on it.
        .target(
            name: "StateUIFoundation",
            path: "lib/StateUI/Foundation/Sources",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
        .testTarget(
            name: "StateUITests",
            dependencies: ["StateUI"],
            path: "lib/StateUI/Core/Tests",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
        .testTarget(
            name: "StateUIFoundationTests",
            dependencies: ["StateUIFoundation"],
            path: "lib/StateUI/Foundation/Tests",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
    ]
)
