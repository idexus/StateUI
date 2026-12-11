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

    /// A KEYED STYLE IS FOUND UNDER EITHER NAME: a link's key asked for by a link in a button's form, and a button's
    /// by a button in a link's form.
    func testAKeyedStyleIsFoundUnderEitherName() {
        let (quiet, loud) = (StyleKey<Link>("quiet"), StyleKey<Button>("loud"))
        let sheet = StyleSheet {
            Style<Link>(quiet).textColor(.gray)
            Style<Button>(loud).textColor(.red)
        }
        func color(_ node: Node) -> MemberValue? { Renders().render(node, styles: sheet).properties["textColor"] }
        XCTAssertEqual(color(Link("Terms", address: "u").style(quiet).node), Color.gray.memberValue)
        XCTAssertEqual(color(Link("Terms", address: "u").kind(.button).style(quiet).node), Color.gray.memberValue)
        XCTAssertEqual(color(Button("Save") {}.kind(.link).style(loud).node), Color.red.memberValue)
        XCTAssertEqual(color(Button("Save") {}.style(loud).node), Color.red.memberValue)
    }
}
