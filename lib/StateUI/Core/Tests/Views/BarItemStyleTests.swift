// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An item on a bar is styled as a control is: a style for every one of its kind or by its key, its own values over
// it, and its control states followed from the pointer and the press.

import XCTest
@_spi(Host) @testable import StateUI

extension StyleKey where Target == ToolbarButton {
    fileprivate static let outlined = StyleKey("Outlined")
}

extension StyleKey where Target == Button {
    fileprivate static let keyed = StyleKey("Keyed")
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

    /// What a sheet dressing a bar's groups, actions and settings lands on a page's bar at either edge: each item's
    /// values and the states it wears, a page's button styles reaching none of them.
    private func barLook(_ sheet: StyleSheet, on edge: ToolbarEdge) -> [String] {
        let pin = State(wrappedValue: false)
        var lines: [String] = []
        do {
            let page = Text("Page").toolbar(edge) {
                ToolbarGroup {
                    Button("Save") {}
                    Toggle("Pin", isOn: pin.projectedValue)
                }
                Button("Share") {}.textColor(.green)
                Button("Sign out") {}.placement(at: .end).style(.outlined)
                Button("Delete") {}.role(.destructive)
                Button("Keyed") {}.style(.keyed)
            }.node
            func walk(_ node: Node) {
                if [ToolbarGroupContract.nodeType, ToolbarButtonContract.nodeType, ToolbarToggleContract.nodeType]
                    .contains(node.type) {
                    let dressed = styled(node, with: sheet)
                    let words = node.properties[TextElementContract.text.token]?.string ?? "group"
                    let values = dressed.properties.filter { $0.key != TextElementContract.text.token }
                        .map { "\($0.key.name.split(separator: ".").last ?? "")=\(said($0.value))" }.sorted()
                    let states = dressed.controlStates.map { state in
                        "\(state.key.name){\(state.setters.map { "\($0.key.name.split(separator: ".").last ?? "")=\(said($0.value))" }.sorted().joined(separator: " "))}"
                    }
                    lines.append(([words] + values + states).joined(separator: " "))
                }
                node.children.forEach(walk)
            }
            walk(page)
        }
        return lines
    }

    /// A value as a line of the transcript says it: a color in hex, a list in brackets.
    private func said(_ value: MemberValue) -> String {
        switch value {
        case .color(let red, let green, let blue, let alpha):
            "#" + [red, green, blue, alpha].map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
        case .values(let values): "[" + values.map(said).joined(separator: ",") + "]"
        case .numbers(let numbers): "[" + numbers.map { "\($0)" }.joined(separator: ",") + "]"
        case .number(let number): "\(number)"
        case .enumeration(let number): "e\(number)"
        case .bool(let bool): "\(bool)"
        default: "\(value)"
        }
    }

    /// THE BAR'S LOOK STANDS AS IT STOOD: a sheet saying every member and state of a bar's items lands the same on
    /// either edge.
    func testTheBarsLookLandsAsPinned() throws {
        let sheet = StyleSheet {
            Style<Button>().background(.red)
            Style<Button>(role: .destructive).textColor(.red)
            Style<Button>(.keyed).background(.blue)
            Style<ToolbarGroup>()
                .background(.white).shape(.roundedRectangle(12)).stroke(.gray).lineWidth(1).padding(3).spacing(2)
                .controlState(.hovered) { $0.stroke(.blue) }
            Style<ToolbarButton>()
                .fontWeight(.semibold).shape(.roundedRectangle(9)).padding(horizontal: 12, vertical: 0)
                .textColor(.gray)
                .controlState(.hovered) { $0.background(.gray) }
                .controlState(.pressed) { $0.background(.green) }
            Style<ToolbarButton>(.outlined).stroke(.blue).lineWidth(1)
            Style<ToolbarToggle>()
                .fontWeight(.semibold).shape(.roundedRectangle(9))
                .controlState(.hovered) { $0.background(.gray) }
                .controlState(.on) { $0.textColor(.blue) }
        }
        let top = barLook(sheet, on: .top)
        let box = "background=#ffffffff lineWidth=1.0 padding=[3.0,3.0,3.0,3.0]"
        let outline = "stroke=[e1,#808080ff] Hovered{stroke=[e1,#0000ffff]}"
        let group = "group \(box) shape=[e1,12.0] spacing=2.0"
        let face = "fontWeight=e2 padding=[12.0,0.0,12.0,0.0]"
        let states = "Hovered{background=#808080ff} Pressed{background=#008000ff}"
        // Share's own color over the style's; Sign out's key standing in place of the one every action wears;
        // Delete's role and every action's page style reaching none; a page's key written before its place left out.
        XCTAssertEqual(top, [
            "\(group) \(outline)",
            "Save \(face) shape=[e1,9.0] textColor=#808080ff \(states)",
            "Pin fontWeight=e2 isOn=false shape=[e1,9.0] Hovered{background=#808080ff} On{textColor=#0000ffff}",
            "\(group) standsAlone=true \(outline)",
            "Share \(face) shape=[e1,9.0] textColor=#008000ff \(states)",
            "group \(box) position=e0 shape=[e1,12.0] spacing=2.0 standsAlone=true \(outline)",
            "Sign out lineWidth=1.0 stroke=[e1,#0000ffff]",
            "\(group) standsAlone=true \(outline)",
            "Delete \(face) role=e1 shape=[e1,9.0] textColor=#808080ff \(states)",
            "\(group) standsAlone=true \(outline)",
            "Keyed \(face) shape=[e1,9.0] textColor=#808080ff \(states)",
        ])
        XCTAssertEqual(
            barLook(sheet, on: .bottom).map { $0.split(separator: " ").filter { $0 != "barEdge=e1" }.joined(separator: " ") }, top,
            "the foot's items dressed as the top's")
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
