// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An item on a bar is styled as a control is: a style for every one of its kind or by its key, its own values over
// it, and its control states followed from the pointer and the press.

import XCTest
@_spi(Host) @testable import StateUI

extension StyleKey where Target == ToolbarButton {
    fileprivate static let outlined = StyleKey("Outlined")
}

@MainActor
final class BarItemStyleTests: XCTestCase {
    private let green = Color(hex: 0x008000).memberValue
    private let blue = Color(hex: 0x0000FF).memberValue

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// Renders `item` alone in a stack, as the element "c", under `styles`.
    private func render(_ renders: Renders, _ item: Node, styles: StyleSheet? = nil) -> HostPatch? {
        renders.render(stack([item], id: "root"), styles: styles).child("c")
    }

    /// Runs the handler the element answers `event` with, then walks what it wrote.
    private func fire(_ renders: Renders, _ patch: HostPatch, _ event: EventKey) -> HostPatch? {
        Renderer.shared.clearInvalidation()
        XCTAssertTrue(renders.fire(patch.events?[event] ?? -1, with: []), "\(event) is heard")
        return renders.revisit(changed: Renderer.shared.pendingChanges).child("c")
    }

    /// A style every item of a kind wears dresses each one, and a keyed one the item asking for it.
    func testAStyleDressesTheItemsItIsFor() throws {
        let sheet = StyleSheet {
            Style<ToolbarButton>().background(.green)
            Style<ToolbarButton>(.outlined).stroke(.blue).lineWidth(1)
        }

        let plain = try XCTUnwrap(render(Renders(), ToolbarButton("Save").id("c").node, styles: sheet))
        let outlined = try XCTUnwrap(render(Renders(), ToolbarButton("Sign out").style(.outlined).id("c").node,
                                            styles: sheet))

        XCTAssertEqual(plain.properties["background"], Material.color(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(outlined.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x0000FF)).memberValue)
        XCTAssertNil(outlined.properties["background"], "a keyed style stands in place of the one every item wears")
    }

    /// An item's own state is written on it: the pointer coming over it shows the state's values, and leaving gives
    /// its own back.
    func testAButtonsStateFollowsThePointer() throws {
        let renders = Renders()
        let item = ToolbarButton("Share").controlState(.hovered) { $0.textColor(.green) }.id("c")
        let button = try XCTUnwrap(render(renders, item.node))
        XCTAssertEqual(button.eventNames, ["pointerEntered", "pointerExited"])

        XCTAssertEqual(fire(renders, button, "pointerEntered")?.properties["textColor"], green)
        XCTAssertEqual(fire(renders, button, "pointerExited")?.cleared, ["textColor"])
    }

    /// A button on a bar is pressed as a button is.
    func testAButtonsPressShowsItsPressedLook() throws {
        let renders = Renders()
        let item = ToolbarButton("Share").controlState(.pressed) { $0.textColor(.green) }.id("c")
        let button = try XCTUnwrap(render(renders, item.node))

        XCTAssertEqual(fire(renders, button, "pressed")?.properties["textColor"], green)
        XCTAssertEqual(fire(renders, button, "released")?.cleared, ["textColor"])
    }

    /// A group follows the pointer over it: its outline takes another color.
    func testAGroupsOutlineFollowsThePointer() throws {
        let renders = Renders()
        var group = ToolbarGroup { ToolbarButton("Add") }
            .stroke(.green)
            .controlState(.hovered) { $0.stroke(.blue) }
            .node
        group.identify("c")
        let shown = try XCTUnwrap(render(renders, group))

        XCTAssertEqual(shown.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(fire(renders, shown, "pointerEntered")?.properties["BorderElement.stroke"], Brush.solidColor(Color(hex: 0x0000FF)).memberValue)
    }

    /// A setting wears its on look while it stands on.
    func testASettingWearsItsOnLook() throws {
        let item = ToolbarToggle("Pin", isOn: true).controlState(.on) { $0.textColor(.blue) }.id("c")

        XCTAssertEqual(try XCTUnwrap(render(Renders(), item.node)).properties["textColor"], blue)
    }

    /// A group style dresses every group on a bar: one its author declared, and a lone item's own.
    func testAGroupStyleDressesEveryGroupOnABar() throws {
        let sheet = StyleSheet { Style<ToolbarGroup>().background(.green) }
        var declared = ToolbarGroup { ToolbarButton("Add") }.node
        declared.identify("c")
        var lone = try XCTUnwrap(ToolbarButton("Sort").standingAlone.first)
        lone.identify("c")

        XCTAssertEqual(try XCTUnwrap(render(Renders(), declared, styles: sheet)).properties["background"],
                       Material.color(Color(hex: 0x008000)).memberValue)
        XCTAssertEqual(try XCTUnwrap(render(Renders(), lone, styles: sheet)).properties["background"],
                       Material.color(Color(hex: 0x008000)).memberValue)
    }

    /// A group's style says the room between its buttons and inside it, and a button's the room inside it.
    func testAStyleSaysTheRoomOfAGroupAndAButton() throws {
        let sheet = StyleSheet {
            Style<ToolbarGroup>().spacing(2).padding(3)
            Style<ToolbarButton>().padding(horizontal: 12, vertical: 0)
        }
        var group = ToolbarGroup { ToolbarButton("Add") }.node
        group.identify("c")

        let shown = try XCTUnwrap(render(Renders(), group, styles: sheet))
        let button = try XCTUnwrap(render(Renders(), ToolbarButton("Save").id("c").node, styles: sheet))
        XCTAssertEqual(shown.properties["ToolbarGroup.spacing"], .number(2))
        XCTAssertEqual(shown.properties["padding"], Insets(3).memberValue)
        XCTAssertEqual(button.properties["padding"], Insets(horizontal: 12, vertical: 0).memberValue)
    }
}
