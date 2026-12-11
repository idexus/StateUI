// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A button takes a form - the platform's button or its link - which makes another native control, and a menu or a
/// bar stands it in its own.
/// Design: docs/design/views/controls.md#a-buttons-form
@MainActor
final class ButtonKindTests: XCTestCase {
    private static let kind = ButtonContract.kind.token

    /// A KIND IS WRITTEN WHERE IT IS SAID: a button saying none writes none, and is the platform's button.
    func testAKindIsWrittenWhereItIsSaid() {
        XCTAssertNil(Button("Save") {}.node.properties[Self.kind], "none said, none written")
        XCTAssertEqual(Button("Save") {}.kind(.link).node.properties[Self.kind], ButtonKind.link.memberValue)
        XCTAssertEqual(Button("Save") {}.kind(.link).kind(.button).node.properties[Self.kind], ButtonKind.button.memberValue)
        XCTAssertEqual(ButtonKind.allCases.map(\.rawValue), [0, 1], "numbered by StateUI, appended")
    }

    /// ANOTHER KIND IS ANOTHER NATIVE CONTROL: the member makes its element anew, and the patch says so.
    func testAnotherKindMakesTheButtonAnew() {
        XCTAssertTrue(LibraryContracts.remaking.contains(Self.kind))

        let renders = Renders()
        _ = renders.render(VStack { Button("Open") {}.id("open") }.node)
        let patch = renders.render(VStack { Button("Open") {}.kind(.link).id("open") }.node)
        XCTAssertEqual(patch.children.first?.replace, true, "the host makes the control anew")

        let same = renders.render(VStack { Button("Open again") {}.kind(.link).id("open") }.node)
        XCTAssertNotEqual(same.children.first?.replace, true, "other words, the same control")
    }

    /// A MENU AND A BAR STAND A BUTTON IN THEIR OWN FORM: its kind is passed by, and nothing is said of it.
    func testAMenuAndABarPassTheKindBy() {
        let link = Button("Open") {}.kind(.link).node
        for context in [Node(contract: MenuItemContract.self), Node(contract: ToolbarButtonContract.self)] {
            let made = Button.entry(of: link, on: context)
            XCTAssertNil(made.made.properties[Self.kind], "\(context.type.name)")
            XCTAssertEqual(made.leftOut, [], "\(context.type.name): nothing left out by name")
            XCTAssertEqual(made.refusing, [], "\(context.type.name)")
            XCTAssertFalse(made.wordless)
        }
    }

    /// A PLACED BUTTON TAKES THE KIND AS THE BUTTON DOES, its bar's action standing in the bar's own form.
    func testAPlacedButtonTakesTheKind() {
        let placed = Button("Open") {}.placement(at: .overflow).kind(.link)
        XCTAssertEqual(placed.node.properties[Self.kind], ButtonKind.link.memberValue)
        XCTAssertNil(placed.item.node.properties[Self.kind], "the bar's item says none")
    }
}
