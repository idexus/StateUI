// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host reads a control's own content: whether the control is made for it, and which element's view it
/// stands.
/// Design: docs/design/host/tree.md#a-controls-content
@MainActor
final class ControlContentTests: XCTestCase {
    private func button(holding content: [HostPatch]?) -> HostPatch {
        var button = HostPatch(id: .named("button"), type: .button)
        button.properties[.text] = .string("Account")
        guard let content else { return button }
        button.properties[.showsContent] = .bool(true)
        var slot = HostPatch(id: .named("content"), type: .controlContent)
        slot.children = .arranged(content)
        var menu = HostPatch(id: .named("menu"), type: .buttonMenu)
        menu.children = .arranged([HostPatch(id: .named("entry"), type: .menuItem)])
        button.children = .arranged([menu, slot])
        return button
    }

    private func mounted(_ button: HostPatch) throws -> MountedElement {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([button])
        runtime.tree.apply(root, complete: true)
        return try XCTUnwrap(runtime.tree.root?.first(id: .named("button")))
    }

    /// A CONTROL IS MADE FOR CONTENT FROM THE PATCH IT IS MADE FROM, and one saying nothing of it for its words.
    func testAControlIsMadeForContentFromItsFirstPatch() {
        XCTAssertTrue(ControlContent.shows(made: button(holding: [HostPatch(id: .named("row"), type: .stack)])))
        XCTAssertFalse(ControlContent.shows(made: button(holding: nil)))
    }

    /// THE CONTENT IS THE FIRST VIEW UNDER THE SLOT: the slot's own view where it has one, the view an anchor holds
    /// where it stands there, and none for a control of words - its menu's entries are never its content.
    func testTheContentIsTheFirstViewUnderTheSlot() throws {
        let row = HostPatch(id: .named("row"), type: .stack)
        XCTAssertEqual(try mounted(button(holding: [row])).controlContent?.id, .named("row"))

        var anchor = HostPatch(id: .named("anchor"), type: .anchor)
        anchor.children = .arranged([HostPatch(id: .named("words"), type: .text)])
        XCTAssertEqual(try mounted(button(holding: [anchor])).controlContent?.id, .named("words"))

        XCTAssertNil(try mounted(button(holding: nil)).controlContent)
        XCTAssertNil(try mounted(button(holding: [])).controlContent, "a slot holding nothing")
    }

    /// A CONTROL HOLDING CONTENT IS NAMED BY ITS WORDS, which stand nowhere: every host says them to assistive
    /// technology as it says words left out of sight beside a picture; a label of its own stands over them, and a
    /// change of its words says them again.
    func testAControlHoldingContentIsNamedByItsWords() throws {
        let held = try mounted(button(holding: [HostPatch(id: .named("row"), type: .stack)]))
        XCTAssertEqual(held.accessibilityDescription.label, "Account")
        XCTAssertEqual(held.accessibilityDescription.presence, .element, "met as one element")
        XCTAssertTrue(held.changesAccessibility([.text]), "its words changed: named again")
        XCTAssertTrue(held.changesAccessibility([.showsContent]))

        var named = button(holding: [HostPatch(id: .named("row"), type: .stack)])
        named.properties[.accessibilityLabel] = .string("Open my account")
        XCTAssertEqual(try mounted(named).accessibilityDescription.label, "Open my account")

        let plain = try mounted(button(holding: nil))
        XCTAssertNil(plain.accessibilityDescription.label, "a button of words is named by its toolkit")
        XCTAssertFalse(plain.changesAccessibility([.text]))
    }

    /// A CONTROL HOLDING CONTENT LAYS OUT NO WORDS: its place travels as its content asks, where a button of words
    /// stands no narrower than they need on the way.
    func testAControlHoldingContentLaysOutNoWords() throws {
        XCTAssertEqual(try mounted(button(holding: [HostPatch(id: .named("row"), type: .stack)])).layoutValues.words, .none)
        XCTAssertEqual(try mounted(button(holding: nil)).layoutValues.words, .boxed)
    }

    func testAToggleLaysOutItsLabelInItsBoxUnlessItHoldsContent() throws {
        for kind in ToggleKind.allCases {
            var toggle = HostPatch(id: .named("button"), type: .toggle)
            toggle.properties[ToggleContract.kind.token] = kind.memberValue
            toggle.properties[.text] = .string("Sound")
            XCTAssertEqual(try mounted(toggle).layoutValues.words, .boxed)
            toggle.properties[.showsContent] = .bool(true)
            XCTAssertEqual(try mounted(toggle).layoutValues.words, .none)
        }
    }

    /// THE SLOT HAS NO VIEW AND NO LAYOUT PLACES IT: the control stands what it holds.
    func testTheSlotHasNoViewAndNoLayoutPlacesIt() throws {
        let held = try mounted(button(holding: [HostPatch(id: .named("row"), type: .stack)]))
        let slot = try XCTUnwrap(held.children.first { $0.type == .controlContent })

        XCTAssertTrue(slot.isViewless)
        XCTAssertFalse(held.arrangedChildren.contains { $0 === slot })
    }
}
