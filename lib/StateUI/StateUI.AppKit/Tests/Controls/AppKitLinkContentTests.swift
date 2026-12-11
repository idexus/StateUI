// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// What the link's handlers heard, in order.
private final class Heard: @unchecked Sendable {
    var values: [String] = []
}

/// A link holding content: its words and its address.
private struct DocumentationPage: View {
    let heard: Heard
    var enabled = true

    var body: some View {
        VStack {
            Link("Documentation", address: "https://example.com/docs").onClicked { heard.values.append("opened") }
                .isEnabled(enabled).content {
                    VStack {
                        Text("Documentation")
                        Text("example.com")
                    }
                }
        }
        .horizontalAlignment(.start)
    }
}

/// A link holding content stands it over its whole borderless button, and takes the hand on it as its own.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class AppKitLinkContentTests: XCTestCase {
    /// A LINK STANDS ITS CONTENT IN PLACE OF ITS WORDS, which name it still, and AppKit's hit test hands a click on it
    /// to the link, which opens once.
    func testALinkStandsItsContentAndTakesTheClick() throws {
        let heard = Heard()
        let host = autoreleasepool { AppKitRuntime.running { DocumentationPage(heard: heard) } }
        defer { host.finish() }
        for controller in host.windowsForTesting { controller.window?.contentView?.layoutSubtreeIfNeeded() }
        host.fileToolkit.holdsLaunchesForTesting = true
        let link = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)

        XCTAssertNotNil(link.contentLayout)
        XCTAssertEqual(link.attributedTitle.string, "", "no words of its own")
        XCTAssertEqual(link.accessibilityLabel(), "Documentation")
        let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: link.superview)
        XCTAssertTrue(link.hitTest(middle) === link, "the hand on its content is the link's")
        link.performClick(nil)
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertEqual(heard.values, ["opened"])
        XCTAssertEqual(host.fileToolkit.launchedForTesting, ["https://example.com/docs"], "its address, once")
    }

    /// A DISABLED LINK'S CONTENT OPENS NOTHING: the hand on it is the link's, which takes no click.
    func testADisabledLinksContentOpensNothing() throws {
        let heard = Heard()
        let host = autoreleasepool { AppKitRuntime.running { DocumentationPage(heard: heard, enabled: false) } }
        defer { host.finish() }
        for controller in host.windowsForTesting { controller.window?.contentView?.layoutSubtreeIfNeeded() }
        host.fileToolkit.holdsLaunchesForTesting = true
        let link = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let words = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)

        let middle = words.convert(NSPoint(x: words.bounds.midX, y: words.bounds.midY), to: link.superview)
        XCTAssertTrue(link.hitTest(middle) === link, "the hand on its content is the link's")
        XCTAssertFalse(link.isEnabled)
        link.performClick(nil)
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertEqual(heard.values, [], "a disabled link opens not")
        XCTAssertEqual(host.fileToolkit.launchedForTesting, [], "nothing launched")
    }
}
#endif
