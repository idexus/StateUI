// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A button and a link each write their own form - the platform's button, its link - which makes another native
/// control, and a menu or a bar stands either in its own.
/// Design: docs/design/views/controls.md#a-buttons-form
@MainActor
final class ButtonKindTests: XCTestCase {
    private static let kind = ButtonContract.kind.token

    /// EACH WRITES ITS OWN FORM: a button writes none and is the platform's button; a link writes the platform's link.
    func testEachWritesItsOwnForm() {
        XCTAssertNil(Button("Save") {}.node.properties[Self.kind], "a button writes none")
        XCTAssertEqual(Button("Save") {}.node.buttonKind, .button)
        XCTAssertEqual(Link("Docs", address: "https://stateui.dev").node.properties[Self.kind], ButtonKind.link.memberValue)
        XCTAssertEqual(ButtonKind.allCases.map(\.rawValue), [0, 1], "numbered by StateUI, appended")
    }

    /// ANOTHER FORM IS ANOTHER NATIVE CONTROL: the member makes its element anew, and the patch says so - written,
    /// past the views, through the contract's typed member.
    func testAnotherFormMakesTheButtonAnew() {
        XCTAssertTrue(LibraryContracts.remaking.contains(Self.kind))

        let renders = Renders()
        _ = renders.render(VStack { Button("Open") {}.id("open") }.node)
        let patch = renders.render(VStack { Button("Open") {}.setValue(ButtonContract.kind, .link).id("open") }.node)
        XCTAssertEqual(patch.children.first?.replace, true, "the host makes the control anew")

        let same = renders.render(VStack { Button("Open again") {}.setValue(ButtonContract.kind, .link).id("open") }.node)
        XCTAssertNotEqual(same.children.first?.replace, true, "other words, the same control")
    }

    /// A MENU AND A BAR STAND A LINK IN THEIR OWN FORM: its form is passed by, and nothing is said of it.
    func testAMenuAndABarPassTheFormBy() {
        let link = Link("Open", address: "https://stateui.dev").node
        for context in [Node(contract: MenuItemContract.self), Node(contract: ToolbarButtonContract.self)] {
            let made = Link.entry(of: link, on: context)
            XCTAssertNil(made.made.properties[Self.kind], "\(context.type.name)")
            XCTAssertEqual(made.leftOut, [], "\(context.type.name): nothing left out by name")
            XCTAssertEqual(made.refusing, [], "\(context.type.name)")
            XCTAssertFalse(made.wordless)
        }
    }

    /// A PLACED LINK STANDS IN A LINK'S FORM ON A PAGE, its bar's action in the bar's own form.
    func testAPlacedLinkKeepsItsForm() {
        let placed = Link("Open", address: "https://stateui.dev").placement(at: .overflow)
        XCTAssertEqual(placed.node.properties[Self.kind], ButtonKind.link.memberValue)
        XCTAssertNil(placed.barItem.node.properties[Self.kind], "the bar's item says none")
    }
}
