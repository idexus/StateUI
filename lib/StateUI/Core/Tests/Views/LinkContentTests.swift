// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A link's own content.
/// Design: docs/design/views/controls.md#a-controls-own-content
@MainActor
final class LinkContentTests: XCTestCase {
    final class Count { var built = 0 }

    override func tearDown() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// A LINK HOLDS CONTENT AS A BUTTON DOES: it says so, its views stand under the slot, deaf to the hand and out of a
    /// reader's way, made on a page alone - a menu and a bar show its words, say `content` is left out and never run
    /// the builder.
    func testALinkHoldsContentOnAPageAlone() throws {
        let (page, bar, menu) = (Count(), Count(), Count())
        func link(_ count: Count) -> Link {
            Link("Documentation", address: "https://example.com") {
                count.built += 1
                return Text("Documentation")
            }
        }

        let shown = Renders().settled(VStack { link(page) }.node)
        let made = try XCTUnwrap(shown.subtree.first { $0.type == .button })
        XCTAssertEqual(made.properties["showsContent"], .bool(true))
        let slot = try XCTUnwrap(shown.subtree.first { $0.type == .controlContent })
        let words = try XCTUnwrap(slot.subtree.first { $0.type == .text })
        XCTAssertEqual(words.properties["ignoresInput"], .bool(true))
        XCTAssertEqual(words.properties["accessibilityPresence"], AccessibilityPresence.hiddenWithContents.memberValue)
        XCTAssertEqual(page.built, 1)

        let heard = WindowDiagnostics()
        heard.observing {
            _ = Renders().render(VStack { Text("Page").toolbar { link(bar) } }.node)
            _ = Renders().render(VStack { Text("Page").contextMenu { link(menu) } }.node)
        }
        XCTAssertEqual([bar.built, menu.built], [0, 0], "a bar and a menu never make it")
        XCTAssertEqual(heard.complaints.map(\.message), Array(repeating: Link.leftOutOfAMenuOrABar(["content"]), count: 2))
    }

    /// A PART FOLLOWS ITS LINK'S PRESS AS A BUTTON'S: a link is a button holding an address, which reports its press,
    /// so nothing is said of the rule - and a part naming `Link` or `Button` names the same owner.
    func testAPartFollowsItsLinksPressAsAButtons() {
        XCTAssertEqual(Link.contentOwner, Button.contentOwner)
        let before = SaidOnce.shared.everySaid.count
        _ = Renders().settled(VStack {
            Link("Documentation", address: "https://example.com") {
                Text("Documentation").controlState(.pressed, of: Link.self) { $0.opacity(0.5) }
            }
        }.node)
        XCTAssertEqual(SaidOnce.shared.everySaid.dropFirst(before).filter { $0.contains("pressed state") }, [])
    }
}
