// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host reads a button's menu: how it opens - as the patch says, never as its click is heard or not -
/// from the patch it is made from and as it stands, whether its arrow shows, and its menu's entries.
@MainActor
final class ButtonMenuTests: XCTestCase {
    private func button(
        menu: Bool, clicks: Bool, opening: MenuOpening? = nil, arrow: Bool? = nil, type: NodeType = .button
    ) -> HostPatch {
        var button = HostPatch(id: .named("button"), type: type)
        button.properties[.text] = .string("Save")
        if clicks { button.events = .replace([.clicked: 1]) }
        if let opening { button.properties[.menuOpening] = opening.memberValue }
        if let arrow { button.properties[.showsMenuArrow] = .bool(arrow) }
        if menu {
            var slot = HostPatch(id: .named("menu"), type: .buttonMenu)
            slot.children = .arranged([
                HostPatch(id: .named("mail"), type: .menuItem),
                HostPatch(id: .named("line"), type: .menuSeparator),
                HostPatch(id: .named("link"), type: .menuItem),
            ])
            button.children = .arranged([slot])
        }
        return button
    }

    /// A SCREEN READER REACHES A SPLIT'S MENU BY ITS ARROW: every split offers its arrow a road of its own, named by
    /// the platform's word for more - a reader reaches no part of a press; a button opening its menu by its click, a
    /// held one and a button with no menu offer none.
    /// Design: docs/design/views/controls.md#a-buttons-menu
    func testAScreenReaderReachesASplitsMenuByItsArrow() {
        let more = CoreLink().chromeWords.more
        XCTAssertFalse(more.isEmpty)
        XCTAssertEqual(ButtonMenu.arrowWords(for: .arrow), more)
        for opening in MenuOpening.allCases where opening != .arrow {
            XCTAssertNil(ButtonMenu.arrowWords(for: opening), "\(opening)")
        }
    }

    /// A button holding a menu splits unless its patch says otherwise; whether its click is heard decides nothing.
    func testAButtonIsMadeToOpenItsMenuAsItsPatchSays() {
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: false, clicks: true)), .none)
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: true, clicks: true)), .arrow)
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: true, clicks: false)), .arrow, "no click decides nothing")
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: true, clicks: true, opening: .longPress)), .longPress)
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: true, clicks: false, opening: .click)), .click)
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: true, clicks: true, opening: .click)), .click,
                       "a heard click decides nothing")
        XCTAssertEqual(ButtonMenu.opening(made: button(menu: false, clicks: false, opening: .click)), .none)
        XCTAssertEqual(ButtonMenu.opening(made: nil), .none)
    }

    /// A held press opens a page's button's context menu where its click is its own - plain or split - and never a
    /// menu's, whose click opens its own, nor any other view's, nor a button's with no context menu.
    func testAHeldPressOpensAButtonsContextMenu() throws {
        func held(_ patch: HostPatch) throws -> Bool {
            let runtime = HostRuntime.still()
            runtime.tree.apply(patch, complete: true)
            return ButtonMenu.opensContextMenuHeld(try XCTUnwrap(runtime.tree.root))
        }
        func context(_ patch: HostPatch, entries: Int = 1) -> HostPatch {
            var patch = patch
            var slot = HostPatch(id: .named("context"), type: .contextMenu)
            slot.children = .arranged((0..<entries).map { HostPatch(id: .named("entry\($0)"), type: .menuItem) })
            let held = if case .arranged(let children) = patch.children { children } else { [HostPatch]() }
            patch.children = .arranged(held + [slot])
            return patch
        }
        XCTAssertTrue(try held(context(button(menu: false, clicks: true))), "a plain button")
        XCTAssertTrue(try held(context(button(menu: true, clicks: true))), "a split button")
        XCTAssertFalse(try held(context(button(menu: true, clicks: false, opening: .click))), "a menu's click opens its own")
        XCTAssertFalse(try held(button(menu: false, clicks: true)), "no context menu")
        XCTAssertFalse(try held(context(button(menu: false, clicks: true), entries: 0)), "a context menu of no entries")
        var text = HostPatch(id: .named("text"), type: .text)
        text.properties[.text] = .string("Words")
        XCTAssertFalse(try held(context(text)), "a view's own, which a held mouse press does not open")
    }

    /// A button opening its menu by its click shows its arrow unless the tree says it shows none; another shows
    /// none of its own.
    func testAnArrowShowsUnlessTheTreeSaysNone() throws {
        func shows(_ patch: HostPatch) throws -> Bool {
            let runtime = HostRuntime.still()
            runtime.tree.apply(patch, complete: true)
            return ButtonMenu.showsArrow(try XCTUnwrap(runtime.tree.root))
        }
        XCTAssertTrue(try shows(button(menu: true, clicks: false, opening: .click)))
        XCTAssertFalse(try shows(button(menu: true, clicks: false, opening: .click, arrow: false)))
        XCTAssertFalse(try shows(button(menu: true, clicks: true)), "a split button's arrow is its own part")
        XCTAssertFalse(try shows(button(menu: true, clicks: true, opening: .longPress)))
    }

    func testAButtonIsMadeShowingItsArrowAsItsPatchSays() {
        XCTAssertTrue(ButtonMenu.showsArrow(made: button(menu: true, clicks: false, opening: .click)))
        XCTAssertFalse(ButtonMenu.showsArrow(made: button(menu: true, clicks: false, opening: .click, arrow: false)))
        XCTAssertFalse(ButtonMenu.showsArrow(made: button(menu: true, clicks: true)), "a split button's arrow is a part")
        XCTAssertFalse(ButtonMenu.showsArrow(made: button(menu: true, clicks: true, opening: .longPress)))
        XCTAssertFalse(ButtonMenu.showsArrow(made: button(menu: false, clicks: false)))
    }

    func testAMountedButtonSaysItsKindAndItsEntries() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(button(menu: true, clicks: false, opening: .click), complete: true)
        let mounted = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(ButtonMenu.opening(of: mounted), .click)
        XCTAssertEqual(ButtonMenu.entries(of: mounted).map(\.kind), [.item, .separator, .item])
        XCTAssertTrue(mounted.children.first?.isViewless == true, "a button's menu has no view of its own")
    }

    /// A bar's button holding a menu opens it as a button does: as its patch says, its click heard or not.
    func testABarsButtonOpensItsMenuAsAButtonDoes() throws {
        func opening(_ patch: HostPatch) throws -> MenuOpening {
            let runtime = HostRuntime.still()
            runtime.tree.apply(patch, complete: true)
            return ButtonMenu.opening(of: try XCTUnwrap(runtime.tree.root))
        }
        XCTAssertEqual(try opening(button(menu: true, clicks: false, opening: .click, type: .toolbarButton)), .click)
        XCTAssertEqual(try opening(button(menu: true, clicks: false, type: .toolbarButton)), .arrow)
        XCTAssertEqual(try opening(button(menu: true, clicks: true, type: .toolbarButton)), .arrow)
        XCTAssertEqual(try opening(button(menu: true, clicks: true, opening: .longPress, type: .toolbarButton)), .longPress)
        XCTAssertEqual(try opening(button(menu: false, clicks: true, type: .toolbarButton)), .none)
    }

    /// A tool in a workspace panel's `…` stands as the same button behind a bar's overflow does: the core's `…` and the
    /// host layer's overflow say one thing for a split button, a menu and a button whose menu holds nothing.
    func testAPanelsMenuSaysWhatABarsOverflowSays() throws {
        func said(_ entry: MenuEntry) -> String {
            switch entry.kind {
            case .separator: "-"
            case .submenu: "\(entry.title)[\(entry.entries.map(said).joined(separator: ";"))]"
            case .choices: "{\(entry.entries.map(said).joined(separator: ";"))}"
            case .heading: "#\(entry.title)"
            case .item, .option: entry.title
            }
        }
        func said(_ node: Node) -> String {
            let words = node.properties[TextElementContract.text.token]?.string ?? "?"
            switch node.type {
            case MenuSeparatorContract.nodeType: return "-"
            case MenuContract.nodeType: return "\(words)[\(node.children.map(said).joined(separator: ";"))]"
            case MenuHeadingContract.nodeType: return "#\(words)"
            case MenuPickerContract.nodeType:
                return "{\((node.properties[ChoiceElementContract.options.token]?.strings ?? []).joined(separator: ";"))}"
            default: return words
            }
        }
        func barButton(_ element: MountedElement) -> MountedElement? {
            element.type == .toolbarButton ? element : element.children.lazy.compactMap(barButton).first
        }
        let tools: [(tool: Node, onABar: () -> ToolbarContent)] = [
            (Button("Save") {}.menu { Button("Save as") {} }.node, {
                ToolbarBuilder.buildExpression(Button("Save") {}.menu { Button("Save as") {} }.placement(at: .overflow))
            }),
            (Menu("Sort") { Button("By name") {} }.node, {
                ToolbarBuilder.buildExpression(Menu("Sort") { Button("By name") {} }.placement(at: .overflow))
            }),
            (Button("Pin") {}.menu {}.node, {
                ToolbarBuilder.buildExpression(Button("Pin") {}.menu {}.placement(at: .overflow))
            }),
        ]
        var panel: [String] = []
        for (tool, onABar) in tools {
            let runtime = HostRuntime.still()
            runtime.tree.apply(Differ().reconcile(nil, with: VStack { Text("Page").toolbar(.top, onABar) }.node).patch,
                               complete: true)
            let button = try XCTUnwrap(runtime.tree.root.flatMap(barButton))
            let inPanel = SplitGroupMenu.overflowEntries(of: tool).map(said).joined(separator: ";")
            XCTAssertEqual(inPanel, said(ButtonMenu.overflowEntry(of: button)))
            panel.append(inPanel)
        }
        XCTAssertEqual(panel, ["Save[Save;-;Save as]", "Sort[By name]", "Pin"], "and what they say")
    }

    /// A bar's button whose menu holds nothing stands behind the overflow as its own item - a split one and one whose
    /// click opens its menu alike - never a submenu of nothing.
    func testABarsButtonWhoseMenuHoldsNothingIsItsOwnItemBehindTheOverflow() throws {
        for opening in [nil, MenuOpening.click] {
            var patch = button(menu: false, clicks: true, opening: opening, type: .toolbarButton)
            patch.children = .arranged([HostPatch(id: .named("menu"), type: .buttonMenu)])
            let runtime = HostRuntime.still()
            runtime.tree.apply(patch, complete: true)
            let root = try XCTUnwrap(runtime.tree.root)

            XCTAssertNotNil(ButtonMenu.menu(of: root), "it holds a menu")
            XCTAssertNil(ButtonMenu.inOverflow(root), "which offers nothing there")
            XCTAssertEqual(ButtonMenu.overflowEntry(of: root).kind, .item, "its own item")
        }
    }

    /// Behind the overflow a bar's button holding a menu offers its own action first where its click is its own,
    /// then a line and its menu's entries; one whose click opens its menu, the entries alone.
    func testABarsButtonOffersItsActionAndItsMenuBehindTheOverflow() throws {
        func offered(_ patch: HostPatch) throws -> [String] {
            let runtime = HostRuntime.still()
            runtime.tree.apply(patch, complete: true)
            return ButtonMenu.inOverflow(try XCTUnwrap(runtime.tree.root))?.map { entry in
                entry.kind == .separator ? "-" : entry.element.map { "\($0.id)" } ?? "?"
            } ?? ["its own item"]
        }
        XCTAssertEqual(
            try offered(button(menu: true, clicks: true, type: .toolbarButton)),
            ["named(\"button\")", "-", "named(\"mail\")", "-", "named(\"link\")"])
        XCTAssertEqual(
            try offered(button(menu: true, clicks: false, opening: .click, type: .toolbarButton)),
            ["named(\"mail\")", "-", "named(\"link\")"])
        XCTAssertEqual(try offered(button(menu: false, clicks: true, type: .toolbarButton)), ["its own item"])
    }
}
