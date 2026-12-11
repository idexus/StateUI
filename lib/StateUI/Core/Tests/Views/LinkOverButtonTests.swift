// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) @testable import StateUI
import XCTest

/// A link is a view over the button's node - a button in a link's form holding an address - taking what a button takes
/// but its menu and its role in a window, its look a link's own.
/// Design: docs/design/views/controls.md#a-buttons-form
@MainActor
final class LinkOverButtonTests: XCTestCase {
    private static let (kind, address) = (ButtonContract.kind.token, ButtonContract.address.token)

    /// A LINK IS THE BUTTON'S NODE IN A LINK'S FORM, HOLDING ITS ADDRESS - written, or a state's - and stands as the
    /// platform's button where it says so, its address its own still; a button in a link's form holds none.
    func testALinkIsTheButtonsNodeInALinksFormHoldingItsAddress() {
        let link = Link("Terms", address: "https://stateui.dev/terms").node
        XCTAssertEqual(link.type, ButtonContract.nodeType)
        XCTAssertEqual(link.properties[Self.kind], ButtonKind.link.memberValue)
        XCTAssertEqual(link.properties[Self.address], .string("https://stateui.dev/terms"))
        XCTAssertEqual(link.properties[TextElementContract.text.token], .string("Terms"))
        XCTAssertTrue(link.holdsAddress)

        let standing = Link("Terms", address: "https://stateui.dev/terms").kind(.button).node
        XCTAssertEqual(standing.properties[Self.kind], ButtonKind.button.memberValue)
        XCTAssertEqual(standing.properties[Self.address], .string("https://stateui.dev/terms"), "its address still")

        let held = State(wrappedValue: "https://stateui.dev")
        let carried = Link("Home", address: held.projectedValue).node
        XCTAssertNotNil(carried.driven[Self.address], "the address a state's, carried")
        XCTAssertNil(carried.properties[Self.address])
        XCTAssertTrue(carried.holdsAddress)
        XCTAssertEqual(carried.properties[Self.kind], ButtonKind.link.memberValue)

        let action = Button("Forgot password?") {}.kind(.link).node
        XCTAssertFalse(action.holdsAddress, "an action in a link's form holds no address")
        XCTAssertEqual(action.buttonKind, .link)
        XCTAssertEqual(Button("Save") {}.node.buttonKind, .button)
        XCTAssertEqual(Text("Words").node.buttonKind, .button, "nothing but a button has a form")
    }

    /// A BUTTON AND A LINK UNDER ONE ID ARE TWO CONTROLS, TWO ADDRESSES ONE: a link written where a button stood, or a
    /// button where a link stood, is made anew whatever form either stands in - a host stands another native control
    /// for each - while a link's address, written anew or carried from a state, changes in place.
    func testAButtonAndALinkAreMadeAnewAnAddressChangesInPlace() throws {
        let renders = Renders()
        _ = renders.render(VStack { Button("Docs") {}.id("docs") }.node)
        let linked = renders.render(VStack { Link("Docs", address: "https://stateui.dev").id("docs") }.node)
        XCTAssertEqual(linked.children.first?.replace, true, "a link where a button stood")

        let moved = renders.render(VStack { Link("Docs", address: "https://stateui.dev/docs").id("docs") }.node)
        XCTAssertNotEqual(moved.children.first?.replace, true, "another address, the same control")
        XCTAssertEqual(moved.subtree.first { $0.type == .button }?.properties[Self.address], .string("https://stateui.dev/docs"))

        let back = renders.render(VStack { Button("Docs") {}.id("docs") }.node)
        XCTAssertEqual(back.children.first?.replace, true, "a button where a link stood")

        // Two meanings whatever form each stands in: an action drawn as a link, a link standing as a button.
        let held = State(wrappedValue: "https://stateui.dev")
        let pairs: [(String, Node, Node)] = [
            ("a link where an action in a link's form stood",
             VStack { Button("Docs") {}.kind(.link).id("docs") }.node,
             VStack { Link("Docs", address: "https://stateui.dev").id("docs") }.node),
            ("an action where a link in a button's form stood",
             VStack { Link("Docs", address: "https://stateui.dev").kind(.button).id("docs") }.node,
             VStack { Button("Docs") {}.kind(.button).id("docs") }.node),
            ("a link of a state's address where an action in a link's form stood",
             VStack { Button("Docs") {}.kind(.link).id("docs") }.node,
             VStack { Link("Docs", address: held.projectedValue).id("docs") }.node),
        ]
        for (said, before, after) in pairs {
            let pair = Renders()
            _ = pair.render(before)
            XCTAssertEqual(pair.render(after).children.first?.replace, true, said)
        }

        let address = State(wrappedValue: "https://stateui.dev")
        let bound = Renders()
        bound.settled(VStack { Link("Docs", address: address.projectedValue).id("docs") }.node)
        Renderer.shared.clearInvalidation()
        address.wrappedValue = "https://stateui.dev/docs"
        let carried = bound.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertFalse(carried.subtree.contains { $0.replace }, "an address from a state moves, the same control")

        // Described again - its parent rebuilt - a link of a state's address is the same control: it held one before.
        let again = bound.render(VStack { Link("Docs", address: address.projectedValue).id("docs") }.node)
        XCTAssertNotEqual(again.children.first?.replace, true, "described again, the same control")
        let written = Renders()
        _ = written.render(VStack { Link("Docs", address: "https://stateui.dev").id("docs") }.node)
        let rebuilt = written.render(VStack { Link("Docs", address: "https://stateui.dev").id("docs") }.node)
        XCTAssertNotEqual(rebuilt.children.first?.replace, true, "a written address described again, the same control")
    }

    /// A LINK TAKES WHAT A BUTTON TAKES BUT ITS MENU AND ITS ROLE, method by method as the API records them, and hears
    /// its click by `onClicked` where a button takes its action: a method a button gains, a link gains or is named here.
    func testALinkTakesWhatAButtonTakesButItsMenuAndItsRole() throws {
        let record = try APISurfaceTests.recorded()
        func methods(of type: String) -> Set<String> {
            Set(record.split(separator: "\n").compactMap { line -> String? in
                let prefix = "swift.method \(type)."
                guard line.hasPrefix(prefix), let colon = line.range(of: ": ") else { return nil }
                return String(line[line.index(line.startIndex, offsetBy: prefix.count)..<colon.lowerBound])
            })
        }
        let (button, link) = (methods(of: "Button"), methods(of: "Link"))

        XCTAssertGreaterThan(button.count, 150, "the record names almost none of a button's methods")
        XCTAssertEqual(button.subtracting(link).sorted(), ["menu(_:)", "role(_:)", "showsMenuArrow(_:)"],
                       "a button's alone: its menu and its role in a window")
        XCTAssertEqual(link.subtracting(button).sorted(), ["onClicked(_:)", "onClicked(gate:_:)", "onClicked(policy:_:)"],
                       "a link's alone: hearing its click beside the opening")
    }

    /// A LINK'S LOOK IS A LINK'S OWN: a button's style, its role's and its keys never reach a button in a link's form,
    /// and a link's reaches it written as a `Link` or as a `Button`; a link standing as a button wears a button's.
    func testAStyleIsFoundByTheFormAButtonStandsIn() {
        let sheet = StyleSheet {
            Style<Button>().background(Color.red).padding(9)
            Style<Button>(role: .primary).textColor(.white)
            Style<Link>().textColor(.green)
        }
        func look(_ node: Node) -> HostPatch { Renders().render(node, styles: sheet) }

        let link = look(Link("Terms", address: "https://stateui.dev/terms").node)
        XCTAssertNil(link.properties["background"], "a button's ground never reaches a link")
        XCTAssertNil(link.properties["padding"])
        XCTAssertEqual(link.properties["textColor"], Color.green.memberValue, "a link's own")

        let action = look(Button("Forgot password?") {}.kind(.link).role(.primary).node)
        XCTAssertNil(action.properties["background"], "a button in a link's form wears no button's look")
        XCTAssertEqual(action.properties["textColor"], Color.green.memberValue, "but a link's - and no role's over it")

        let standing = look(Link("Open", address: "https://stateui.dev").kind(.button).node)
        XCTAssertEqual(standing.properties["background"], Color.red.memberValue, "a link standing as a button wears a button's")
        XCTAssertNotEqual(standing.properties["textColor"], Color.green.memberValue)

        let button = look(Button("Save") {}.node)
        XCTAssertEqual(button.properties["background"], Color.red.memberValue)
        XCTAssertNil(button.properties["textColor"], "a link's look reaches no button")
    }

    /// A KEY FINDS ITS OWN TYPE'S STYLE OR NONE: a link's key never wears a button's style of the same name, nor a
    /// button's key a link's.
    func testAKeyFindsItsOwnTypesStyleOrNone() {
        let (forLink, forButton) = (StyleKey<Link>("quiet"), StyleKey<Button>("quiet"))
        func color(_ node: Node, _ sheet: StyleSheet) -> MemberValue? {
            Renders().render(node, styles: sheet).properties["textColor"]
        }
        let buttons = StyleSheet { Style<Button>(forButton).textColor(.red) }
        XCTAssertNil(color(Link("Terms", address: "u").style(forLink).node, buttons), "a link's key, a button's style")
        let links = StyleSheet { Style<Link>(forLink).textColor(.gray) }
        XCTAssertNil(color(Button("Save") {}.style(forButton).node, links), "a button's key, a link's style")
        let both = StyleSheet {
            Style<Button>(forButton).textColor(.red)
            Style<Link>(forLink).textColor(.gray)
        }
        XCTAssertEqual(color(Link("Terms", address: "u").style(forLink).node, both), Color.gray.memberValue, "its own")
        XCTAssertEqual(color(Button("Save") {}.style(forButton).node, both), Color.red.memberValue, "its own")
    }
}
