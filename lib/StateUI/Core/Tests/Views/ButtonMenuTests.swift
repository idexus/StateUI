// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A button's menu: a slot after the button's own children, one a button, and how its menu opens - by its click, an
/// arrow, or held - which its menu, its click and the kind it asks make it; another opening made again.
@MainActor
final class ButtonMenuTests: XCTestCase {
    func testAButtonsMenuTravelsAsASlotHoldingItsEntries() {
        let node = Button("Share").menu {
            Button("Mail")
            Separator()
            Menu("More") { Button("Link") }
        }.node

        XCTAssertEqual(node.children.map(\.type), [.buttonMenu])
        XCTAssertEqual(node.children.first?.children.map(\.type), [.menuItem, .menuSeparator, .menu])
    }

    func testAMenuWrittenAgainStandsInForTheLast() {
        let node = Button("Share")
            .menu { Button("Mail") }
            .menu { Button("Link"); Button("Copy") }
            .node

        XCTAssertEqual(node.children.map(\.type), [.buttonMenu])
        XCTAssertEqual(node.children.first?.children.count, 2)
    }

    /// A button holding a menu splits unless it asks otherwise; a `Menu` says its click opens it. Whether a click is
    /// heard decides nothing.
    func testAButtonOpensItsMenuAsItsOpeningSays() {
        XCTAssertEqual(Button("Go").node.buttonMenuOpening, .none)
        XCTAssertEqual(Button("Go") {}.node.buttonMenuOpening, .none)
        XCTAssertEqual(Button("Save") {}.menu { Button("Save as") }.node.buttonMenuOpening, .arrow)
        XCTAssertEqual(Button("Share").menu { Button("Mail") }.node.buttonMenuOpening, .arrow, "no click decides nothing")
        XCTAssertEqual(Button("Share") {}.menu { Button("Mail") }.node.buttonMenuOpening, .arrow)
        XCTAssertEqual(Button("Save") {}.contextMenu { Button("Save as") }.node.buttonMenuOpening, .none,
                       "a held menu is the button's context menu, no menu of the button's")
        XCTAssertEqual(Menu("Share") { Button("Mail") }.node.buttonMenuOpening, .click)
        XCTAssertNil(Button("Save") {}.menu { Button("Save as") }.node.properties[.menuOpening],
                     "the opening written only as asked")
        XCTAssertEqual(Menu("Share") { Button("Mail") }.node.properties[.menuOpening],
                       ResolvedButtonMenuOpening.click.memberValue, "a menu says its click opens it")
    }

    /// A button made one kind and described another is made again - the toolkit makes each of its own control - and
    /// one of the same kind is changed in place.
    func testAButtonOfAnotherKindIsMadeAgain() {
        let renders = Renders()
        renders.render(Menu("Save") { Button("Save as") }.id("b").node)

        let same = renders.render(Menu("Save") { Button("Save a copy") }.id("b").node)
        XCTAssertFalse(same.replace, "the same kind, another entry")

        let split = renders.render(Button("Save") {}.menu { Button("Save a copy") }.id("b").node)
        XCTAssertTrue(split.replace, "a button of its own action splits")

        let plain = renders.render(Button("Save") {}.id("b").node)
        XCTAssertTrue(plain.replace, "no menu, a button")

        let held = renders.render(Button("Save") {}.contextMenu { Button("Save a copy") }.id("b").node)
        XCTAssertFalse(held.replace, "a context menu makes no other button: the same button, offering it")
    }

    /// A button whose arrow is described otherwise is made again: a toolkit makes a button opening its menu with an
    /// arrow and one without of controls of their own.
    func testAButtonShowingItsArrowOtherwiseIsMadeAgain() {
        let renders = Renders()
        renders.render(Menu("Share") { Button("Mail") }.id("b").node)

        let bare = renders.render(Menu("Share") { Button("Mail") }.showsMenuArrow(false).id("b").node)
        XCTAssertTrue(bare.replace, "its arrow taken away")
    }
}
