// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A style says the picture of every control wearing a button's own properties - a button, a link - and the
/// control's own stands over its style's.
/// Design: docs/design/views/tiers.md#two-halves
@MainActor
final class StyleIconTests: XCTestCase {
    private static let icon = IconElementContract.icon.token

    /// What the button standing on `page` says, wearing `sheet`.
    private func shown(wearing sheet: StyleSheet, _ page: Stack) throws -> HostPatch {
        let patch = Renders().settled(page.node, styles: sheet)
        return try XCTUnwrap(patch.subtree.first { $0.type == .button })
    }

    /// A STYLE SAYS A BUTTON'S AND A LINK'S PICTURE, each by its own style.
    func testAStyleSaysAButtonsAndALinksPicture() throws {
        let sheet = StyleSheet {
            Style<Button>().icon(.share)
            Style<Link>().icon(.link)
        }
        let button = try shown(wearing: sheet, VStack { Button("Send") {} })
        XCTAssertEqual(button.properties[Self.icon], ImageSource.share.memberValue)

        let link = try shown(wearing: sheet, VStack { Link("Docs", address: "https://stateui.dev") })
        XCTAssertEqual(link.properties[Self.icon], ImageSource.link.memberValue, "a link's style, never a button's")
    }

    /// A LINK'S OWN PICTURE STANDS OVER ITS STYLE'S, as every value a control says does.
    func testALinksOwnPictureStandsOverItsStyles() throws {
        let sheet = StyleSheet { Style<Link>().icon(.link) }
        let link = try shown(wearing: sheet, VStack { Link(address: "https://stateui.dev") {
            Label("Docs", icon: .info)
        } })
        XCTAssertEqual(link.properties[Self.icon], ImageSource.info.memberValue)
    }

    /// A STATE SAYS ANOTHER PICTURE of a link, as of a button: a state's setters are a style's.
    func testAControlStateSaysALinksOtherPicture() {
        var link = Link("Docs", address: "https://stateui.dev").controlState(.pressed) { $0.icon(.info) }.node
        link.materialize()
        XCTAssertEqual(link.controlStates.first?.setters[Self.icon], ImageSource.info.memberValue)
    }
}
