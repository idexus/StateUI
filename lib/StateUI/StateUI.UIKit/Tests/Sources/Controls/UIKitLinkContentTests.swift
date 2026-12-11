// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIUIKit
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

/// A link holding content stands it in its button, deaf, so UIKit's hit test answers the link.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class UIKitLinkContentTests: XCTestCase {
    /// A LINK STANDS ITS CONTENT IN PLACE OF ITS WORDS, which name it still, and takes the hand on it, opening once.
    func testALinkStandsItsContentAndTakesTheTap() throws {
        let heard = Heard()
        let host = UIKitRuntime.running { DocumentationPage(heard: heard) }
        defer { host.finish() }
        host.layOut()
        host.fileToolkit.holdsLaunchesForTesting = true
        let link = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)

        XCTAssertNotNil(link.contentLayout)
        XCTAssertNil(link.configuration?.attributedTitle, "no words of its own")
        XCTAssertEqual(link.accessibilityLabel, "Documentation")
        let middle = link.convert(CGPoint(x: words.bounds.midX, y: words.bounds.midY), from: words)
        XCTAssertTrue(link.hitTest(middle, with: nil) === link, "the hand on its content is the link's")
        link.sendActions(for: .primaryActionTriggered)
        host.runtime.pump.turn()
        XCTAssertEqual(heard.values, ["opened"])
        for _ in 0..<5 { host.runtime.pump.turn() }
        XCTAssertEqual(host.fileToolkit.launchedForTesting, ["https://example.com/docs"], "its address, once")
    }

    /// A DISABLED LINK'S CONTENT OPENS NOTHING: UIKit's hit test passes through a disabled link, its content
    /// included, so the hand on it reaches nothing of it.
    func testTheHandPassesThroughADisabledLinksContent() throws {
        let host = UIKitRuntime.running { DocumentationPage(heard: Heard(), enabled: false) }
        defer { host.finish() }
        host.layOut()
        let link = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let words = try XCTUnwrap(host.views(UIKitTextView.self).first)
        let middle = link.convert(CGPoint(x: words.bounds.midX, y: words.bounds.midY), from: words)
        XCTAssertFalse(link.isEnabled)
        let hit = link.hitTest(middle, with: nil)
        XCTAssertTrue(hit.map { !$0.isDescendant(of: link) } ?? true,
                      "the hand on its content reaches nothing of it, but \(String(describing: hit))")
    }
}
