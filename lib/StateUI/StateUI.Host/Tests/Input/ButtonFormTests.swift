// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A button is made as the form its kind says where its menu makes no other control of it; one holding an address
/// opens it as it is clicked; one in a link's form stands as a link does where it says no alignment.
/// Design: docs/design/views/controls.md#a-buttons-form
@MainActor
final class ButtonFormTests: XCTestCase {
    /// A toolkit recording the addresses it opened.
    private final class Presenting: RuntimeToolkit {
        var opened: [String] = []
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) { opened.append(address) }
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    /// A stack holding the buttons `properties` describe, one a patch, named `b0`, `b1`, ...
    private func mounted(_ runtime: HostRuntime, _ properties: [[PropertyKey: MemberValue]]) -> [MountedElement] {
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged(properties.enumerated().map { index, said in
            var button = HostPatch(id: .named("b\(index)"), type: .button)
            button.properties = said
            return button
        })
        runtime.tree.apply(root, complete: true)
        return properties.indices.map { runtime.tree.root!.first(id: .named("b\($0)"))! }
    }

    /// A BUTTON IS MADE AS ITS KIND SAYS, the platform's button where it says none - and as the platform's menu button
    /// where its click or its arrow opens a menu, whatever kind it says; a menu a long press opens leaves its form.
    func testAButtonIsMadeAsItsKindWhereItsMenuMakesNoOtherControl() {
        var patch = HostPatch(id: .named("b"), type: .button)
        XCTAssertEqual(ButtonForm.made(patch), .button, "nothing said")
        XCTAssertEqual(ButtonForm.made(nil), .button, "no patch")
        patch.properties = [ButtonContract.kind.token: ButtonKind.link.memberValue]
        XCTAssertEqual(ButtonForm.made(patch), .link)

        let forms: [(MenuOpening, ButtonKind)] = [(.none, .link), (.longPress, .link), (.click, .button), (.arrow, .button)]
        for (opening, form) in forms {
            XCTAssertEqual(ButtonForm.form(.link, opening: opening), form, "a link opening its menu by \(opening)")
            XCTAssertEqual(ButtonForm.form(.button, opening: opening), .button)
            XCTAssertEqual(ButtonForm.form(nil, opening: opening), .button)
        }

        patch.children = .arranged([HostPatch(id: .named("menu"), type: .buttonMenu)])
        XCTAssertEqual(ButtonForm.made(patch), .button, "a split button, its arrow opening the menu")
        patch.properties[.menuOpening] = MenuOpening.longPress.memberValue
        XCTAssertEqual(ButtonForm.made(patch), .link, "a held menu leaves the click, and the form, its own")
    }

    /// A BUTTON MADE HOLDING AN ADDRESS HOLDS IT BY VALUE OR FROM A STATE: a host that makes another element for one
    /// holding an address - a page's `<a>` - makes it for both; one holding none, and no button, hold none.
    func testAMadeButtonHoldsAnAddressByValueOrFromAState() {
        let address = ButtonContract.address.token
        var patch = HostPatch(id: .named("b"), type: .button)
        XCTAssertFalse(ButtonForm.holdsAddress(made: patch), "nothing said")
        XCTAssertFalse(ButtonForm.holdsAddress(made: nil), "no patch")

        patch.properties = [address: .string("https://www.swift.org")]
        XCTAssertTrue(ButtonForm.holdsAddress(made: patch), "by value")

        patch.properties = [:]
        let attachment = HostStateAttachment(state: 700, direction: .out, door: .text, laneKind: nil)
        patch.driven = .replace([.text: attachment])
        XCTAssertFalse(ButtonForm.holdsAddress(made: patch), "its words from a state are no address")
        patch.driven = .replace([address: attachment, .text: attachment])
        XCTAssertTrue(ButtonForm.holdsAddress(made: patch), "from a state")
        patch.driven = .replace([address: attachment], covered: [address])
        XCTAssertTrue(ButtonForm.holdsAddress(made: patch), "from a state a control's state covers")
        patch.driven = .cover([address])
        XCTAssertFalse(ButtonForm.holdsAddress(made: patch), "a cover alone ties nothing")

        var label = HostPatch(id: .named("l"), type: .text)
        label.properties = [address: .string("https://www.swift.org")]
        XCTAssertFalse(ButtonForm.holdsAddress(made: label), "a button's alone")
    }

    /// A BUTTON HOLDING AN ADDRESS OPENS IT AS IT IS CLICKED, in either form; one holding none, an empty one or one
    /// naming no scheme opens nothing, and one that left opens nothing.
    func testAButtonHoldingAnAddressOpensItAsItIsClicked() {
        let (runtime, toolkit) = (HostRuntime.still(), Presenting())
        runtime.toolkit = toolkit
        let address = ButtonContract.address.token
        let buttons = mounted(runtime, [
            [address: .string("https://www.swift.org"), ButtonContract.kind.token: ButtonKind.link.memberValue],
            [address: .string("https://www.swift.org/blog")],
            [:],
            [address: .string("")],
            [address: .string("docs/intro")],
        ])

        buttons.forEach { $0.send(.clicked, [], in: runtime) }
        XCTAssertEqual(toolkit.opened, ["https://www.swift.org", "https://www.swift.org/blog"])
        XCTAssertEqual(ButtonForm.address(of: buttons[0]), "https://www.swift.org")
        XCTAssertNil(ButtonForm.address(of: buttons[2]))
        XCTAssertNil(ButtonForm.address(of: buttons[3]), "an empty address is none")
        XCTAssertNil(ButtonForm.address(of: buttons[4]), "nor is one naming no scheme")

        buttons[0].send(.pressed, [], in: runtime)
        XCTAssertEqual(toolkit.opened.count, 2, "a press alone opens nothing")

        runtime.tree.root?.leave()
        buttons[0].send(.clicked, [], in: runtime)
        XCTAssertEqual(toolkit.opened.count, 2, "left: nothing opens")
    }

    /// A BUTTON IN A LINK'S FORM STANDS AT THE START OF ITS SLOT where it says no alignment, as a link does - read
    /// and clicked on its words; the platform's button fills it, and an alignment said stands in either.
    func testAButtonInALinksFormStandsAsALinkDoes() {
        let runtime = HostRuntime.still()
        let link = ButtonContract.kind.token
        let buttons = mounted(runtime, [
            [link: ButtonKind.link.memberValue],
            [:],
            [link: ButtonKind.link.memberValue, .horizontalAlignment: HorizontalAlignment.end.memberValue],
        ])

        XCTAssertEqual(ButtonForm.of(buttons[0]), .link)
        XCTAssertEqual(ButtonForm.of(buttons[1]), .button)
        XCTAssertEqual(buttons[0].layoutValues.horizontal, 0, "at the start")
        XCTAssertEqual(buttons[1].layoutValues.horizontal, 3, "filling its slot")
        XCTAssertEqual(buttons[2].layoutValues.horizontal, HorizontalAlignment.end.rawValue, "what it says")
    }
}
