// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host reads a window's shortcuts: what a shortcut acts on, and which element a pressed one reaches - the
/// one nearest the keyboard.
@MainActor
final class KeyboardShortcutsTests: XCTestCase {
    private let save = KeyboardShortcut("s")

    private func element(_ id: String, _ type: NodeType, _ shortcut: KeyboardShortcut?, enabled: Bool = true) -> HostPatch {
        var element = HostPatch(id: .named(id), type: type)
        if let shortcut { element.properties[.keyboardShortcut] = shortcut.memberValue }
        if !enabled { element.properties[.isEnabled] = .bool(false) }
        return element
    }

    private func mount(_ children: [HostPatch]) -> HostRuntime {
        let runtime = HostRuntime.still()
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged(children)
        runtime.tree.apply(root, complete: true)
        return runtime
    }

    /// The first element in reading order stating the shortcut, enabled, is what a press reaches; a context menu's
    /// entry only shows its shortcut.
    func testAPressedShortcutReachesTheFirstEnabledElementStatingIt() throws {
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged([element("entry", .menuItem, save)])
        var row = HostPatch(id: .named("row"), type: .text)
        row.children = .arranged([menu])
        let runtime = mount([row, element("off", .button, save, enabled: false), element("on", .button, save)])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("on"))
        XCTAssertNil(KeyboardShortcuts.target(of: KeyboardShortcut(.escape, modifiers: []), under: root))
        XCTAssertFalse(KeyboardShortcuts.acts(try XCTUnwrap(root.first(id: .named("entry")))))
    }

    /// A toolkit recording the toggles it turned as the user does.
    private final class Turning: RuntimeToolkit {
        var turned: [ElementID] = []
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func focus(_ element: MountedElement) {}
        func turn(_ toggle: MountedElement) { turned.append(toggle.id) }
    }

    /// A toggle's shortcut turns its own control as the user's click does - once, the control then reporting the turn
    /// itself - where a button is clicked and a menu's or a bar's setting chosen; a disabled toggle is turned by none.
    func testAToggleShortcutTurnsItsOwnControl() throws {
        let (ruler, grid) = (KeyboardShortcut("r"), KeyboardShortcut("g"))
        let runtime = mount([element("ruler", .toggle, ruler), element("grid", .toggle, grid, enabled: false)])
        let toolkit = Turning()
        runtime.toolkit = toolkit
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertTrue(KeyboardShortcuts.acts(try XCTUnwrap(root.first(id: .named("ruler")))))
        XCTAssertEqual(KeyboardShortcuts.stated(under: root), [ruler, grid], "a window offers a toggle's shortcut")
        XCTAssertTrue(KeyboardShortcuts.press(ruler, under: root, in: runtime))
        XCTAssertEqual(toolkit.turned, [.named("ruler")], "its own control turned, once")

        XCTAssertFalse(KeyboardShortcuts.press(grid, under: root, in: runtime))
        XCTAssertEqual(toolkit.turned, [.named("ruler")], "a disabled toggle turned by none")
    }

    /// The shortcuts a menu bar's entries state are found apart from the window's others: a toolkit whose main menu
    /// holds them keeps them off the window.
    func testAMenuBarsEntriesShortcutsAreFoundApart() throws {
        let export = KeyboardShortcut("e", modifiers: [.primary, .shift])
        var file = HostPatch(id: .named("file"), type: .menu)
        file.children = .arranged([element("export", .menuItem, export)])
        var bar = HostPatch(id: .named("bar"), type: .menuBar)
        bar.children = .arranged([file])
        let runtime = mount([element("save", .button, save), bar])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.onMenuBar(under: root), [export], "a button's is not the bar's")
        XCTAssertEqual(KeyboardShortcuts.stated(under: root), [save, export])
    }

    /// A shortcut a menu bar's entry and a view in sight both state is the window's, not the bar's alone: the window
    /// hands it to the one nearest the keyboard.
    func testAShortcutTheBarAndAViewStateIsTheWindows() throws {
        var file = HostPatch(id: .named("file"), type: .menu)
        file.children = .arranged([element("document", .menuItem, save)])
        var bar = HostPatch(id: .named("bar"), type: .menuBar)
        bar.children = .arranged([file])
        let runtime = mount([element("panel", .button, save), bar])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.onMenuBar(under: root), [], "the button states it too")
        XCTAssertEqual(KeyboardShortcuts.stated(under: root), [save])
    }

    /// An entry of a button's menu - a `Menu` in content, a button's own `.menu` - is told apart from a menu bar's and
    /// a context menu's, and a shortcut chooses it: a toolkit holding no shortcut there leaves it to the window.
    func testAButtonsMenuEntryIsToldApartAndChosen() throws {
        let (back, export, copy) = (
            KeyboardShortcut(.escape, modifiers: []), KeyboardShortcut("e"), KeyboardShortcut("c"))
        var more = HostPatch(id: .named("more"), type: .menu)
        more.children = .arranged([element("back", .menuItem, back)])
        var held = HostPatch(id: .named("held"), type: .buttonMenu)
        held.children = .arranged([element("saveAs", .menuToggle, save)])
        var button = element("button", .button, nil)
        button.children = .arranged([held])
        var file = HostPatch(id: .named("file"), type: .menu)
        file.children = .arranged([element("export", .menuItem, export)])
        var bar = HostPatch(id: .named("bar"), type: .menuBar)
        bar.children = .arranged([file])
        var context = HostPatch(id: .named("context"), type: .contextMenu)
        context.children = .arranged([element("copy", .menuItem, copy)])
        var row = HostPatch(id: .named("row"), type: .text)
        row.children = .arranged([context])
        let root = try XCTUnwrap(mount([more, button, bar, row]).tree.root)
        let entries = ["back", "saveAs", "export", "copy", "button"].map { name in
            root.first(id: .named(name)).map(KeyboardShortcuts.isButtonMenuEntry) ?? false
        }

        XCTAssertEqual(entries, [true, true, false, false, false], "a button's menu's two forms, and no other")
        XCTAssertEqual(KeyboardShortcuts.target(of: back, under: root)?.id, .named("back"))
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("saveAs"))
    }

    /// Two panels, a field and a button stating the shortcut in each; `secondEnabled` false disables the second's.
    private func panels(secondEnabled: Bool = true) -> [HostPatch] {
        ["first", "second"].map { name in
            var panel = HostPatch(id: .named(name), type: .stack)
            panel.children = .arranged([
                element("\(name).field", .textField, nil),
                element("\(name).save", .button, save, enabled: name == "first" || secondEnabled),
            ])
            return panel
        }
    }

    private func field(_ id: String, _ root: MountedElement) throws -> MountedElement {
        try XCTUnwrap(root.first(id: .named(id)))
    }

    /// A shortcut stated in two panels reaches the button nearest the keyboard - the fewest steps from the element
    /// holding it to the holder they share - and, with nothing holding the keyboard, the first in reading order.
    func testAShortcutStatedTwiceReachesTheOneNearestTheKeyboard() throws {
        let root = try XCTUnwrap(mount(panels()).tree.root)

        let second = try field("second.field", root), first = try field("first.field", root)
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root, focused: second)?.id, .named("second.save"))
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root, focused: first)?.id, .named("first.save"))
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("first.save"), "no keyboard: the first")
        XCTAssertEqual(
            KeyboardShortcuts.target(of: save, under: root, focused: try field("second.save", root))?.id,
            .named("second.save"), "the keyboard on the button itself")
    }

    /// The nearest stating the shortcut, disabled, stops it short of the other panel's: the press reaches none and
    /// is not taken. With nothing holding the keyboard, the first enabled takes it, as ever.
    func testADisabledShortcutNearestTheKeyboardStopsIt() throws {
        let runtime = mount(panels(secondEnabled: false))
        let root = try XCTUnwrap(runtime.tree.root)

        let second = try field("second.field", root)
        XCTAssertNil(KeyboardShortcuts.target(of: save, under: root, focused: second), "stopped short of the first")
        XCTAssertFalse(KeyboardShortcuts.press(save, under: root, in: runtime, focused: second), "not taken")
        XCTAssertEqual(
            KeyboardShortcuts.target(of: save, under: root, focused: try field("first.field", root))?.id,
            .named("first.save"))
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("first.save"))
    }

    /// The list holding the keyboard takes its bare keys itself - Return always, an arrow where it moves the selection -
    /// before a window's shortcut where the platform hands a key to the view first; a key held with another, or any
    /// key of a view that is no list, is the shortcuts'.
    func testTheListHoldingTheKeyboardTakesItsKeysFirst() throws {
        let selected = State<Int?>(wrappedValue: 1)
        Renderer.shared.setApplication(OneWindowApplication {
            ItemsView([1, 2, 3]) { Text("\($0)") }.selection(selected.projectedValue).id("list")
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let list = try XCTUnwrap(runtime.tree.root?.first(type: .itemsView))
        let holders = ItemHolders(list, in: runtime)
        holders.takeEntries()

        XCTAssertTrue(KeyboardShortcuts.listTakes(KeyboardShortcut(.return, modifiers: []), focused: list))
        XCTAssertTrue(KeyboardShortcuts.listTakes(KeyboardShortcut(.downArrow, modifiers: []), focused: list))
        XCTAssertFalse(KeyboardShortcuts.listTakes(KeyboardShortcut(.return), focused: list), "held with another")
        XCTAssertFalse(KeyboardShortcuts.listTakes(KeyboardShortcut(.escape, modifiers: []), focused: list))
        XCTAssertFalse(KeyboardShortcuts.listTakes(KeyboardShortcut(.return, modifiers: []), focused: runtime.tree.root))
        XCTAssertFalse(KeyboardShortcuts.listTakes(KeyboardShortcut(.return, modifiers: []), focused: nil))
        withExtendedLifetime(holders) {}
    }

    /// A button that left presses nothing on its shortcut, kept as it leaves or not: the key goes on, and one staying
    /// beside it is the only one stating it.
    func testAButtonThatLeftPressesNothing() throws {
        let runtime = mount([element("leaving", .button, save), element("staying", .button, save)])
        let root = try XCTUnwrap(runtime.tree.root)
        let leaving = try XCTUnwrap(root.first(id: .named("leaving")))
        let staying = try XCTUnwrap(root.first(id: .named("staying")))

        leaving.deactivate(kept: true)
        defer { leaving.release() }

        XCTAssertEqual(KeyboardShortcuts.stating(save, under: root).map(\.id), [.named("staying")])
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("staying"))
        staying.deactivate()
        XCTAssertNil(KeyboardShortcuts.target(of: save, under: root))
        XCTAssertFalse(KeyboardShortcuts.press(save, under: root, in: runtime), "nothing took it")
    }

    /// Two stating the shortcut as near the keyboard: the first in reading order takes it, and the press says so -
    /// which acts is then not the application's choice. A context menu's entry nearer still only shows its shortcut.
    /// Its own key: a complaint is said once a process.
    func testShortcutsAsNearTheKeyboardGoToTheFirstAndAreSaid() throws {
        let find = KeyboardShortcut("f", modifiers: [.primary, .alt])
        var menu = HostPatch(id: .named("menu"), type: .contextMenu)
        menu.children = .arranged([element("entry", .menuItem, find)])
        var typed = element("typed", .textField, nil)
        typed.children = .arranged([menu])
        var panel = HostPatch(id: .named("panel"), type: .stack)
        panel.children = .arranged([typed, element("one", .button, find), element("two", .button, find)])
        let root = try XCTUnwrap(mount([panel, element("far", .button, find)]).tree.root)

        XCTAssertFalse(hasComplained("primary+alt+f is stated twice"), "said at a press, not as the window is built")
        let target = KeyboardShortcuts.target(of: find, under: root, focused: try field("typed", root))
        XCTAssertEqual(target?.id, .named("one"), "the first of the two as near; the menu's entry acts on nothing")
        XCTAssertTrue(hasComplained("primary+alt+f is stated twice as near the keyboard"))
    }

    /// A shortcut the keyboard's place decides - each panel its own - is no repeat to say.
    func testAShortcutTheKeyboardDecidesIsNotSaid() throws {
        let rename = KeyboardShortcut("r", modifiers: [.primary, .alt])
        let children = ["first", "second"].map { name in
            var panel = HostPatch(id: .named(name), type: .stack)
            panel.children = .arranged([
                element("\(name).field", .textField, nil), element("\(name).rename", .button, rename),
            ])
            return panel
        }
        let root = try XCTUnwrap(mount(children).tree.root)

        XCTAssertEqual(
            KeyboardShortcuts.target(of: rename, under: root, focused: try field("second.field", root))?.id,
            .named("second.rename"))
        XCTAssertFalse(hasComplained("primary+alt+r is stated twice"), "the keyboard decided")
    }

    /// The keyboard in a panel stating none: the panel beside it is nearer than a panel farther off, read first, and
    /// than a bar's item, which stands with the arrangement around them all; a field typed into keeps its bare keys
    /// while the shortcut acts.
    func testAPanelBesideIsNearerThanOneReadFirstAndABar() throws {
        var far = HostPatch(id: .named("far"), type: .stack)
        far.children = .arranged([element("far.save", .button, save)])
        var quiet = HostPatch(id: .named("quiet"), type: .stack)
        quiet.children = .arranged([element("quiet.field", .textField, nil)])
        var loud = HostPatch(id: .named("loud"), type: .stack)
        loud.children = .arranged([element("loud.save", .button, save)])
        var pair = HostPatch(id: .named("pair"), type: .stack)
        pair.children = .arranged([quiet, loud])
        var row = HostPatch(id: .named("row"), type: .stack)
        row.children = .arranged([far, pair])
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([row])
        var group = HostPatch(id: .named("bar"), type: .toolbarGroup)
        group.children = .arranged([element("bar.save", .toolbarButton, save)])
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        stack.children = .arranged([page, group])
        let runtime = mount([stack])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("far.save"), "read first")
        let typed = try field("quiet.field", root)
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root, focused: typed)?.id, .named("loud.save"))
        XCTAssertTrue(KeyboardShortcuts.press(save, under: root, in: runtime, typing: .words, focused: typed))
    }

    /// Where a toolkit holds each element's own shortcut, one stated more than once is the host layer's: sent to the
    /// one nearest the keyboard, and spent where that one is disabled, so the toolkit hands it to no other; one
    /// stated once, and a bare key a field being typed into takes, stay the toolkit's.
    func testAShortcutStatedTwiceIsTheHostLayersWhereAToolkitHoldsEachOne() throws {
        func toggles(secondEnabled: Bool) -> [HostPatch] {
            ["first", "second"].map { name in
                var panel = HostPatch(id: .named(name), type: .stack)
                panel.children = .arranged([
                    element("\(name).field", .textField, nil),
                    element("\(name).ruler", .toggle, save, enabled: name == "first" || secondEnabled),
                    element("\(name).one", .toggle, KeyboardShortcut("1", modifiers: [])),
                ])
                return panel
            }
        }
        for secondEnabled in [true, false] {
            var children = toggles(secondEnabled: secondEnabled)
            children.append(element("grid", .toggle, KeyboardShortcut("g")))
            let runtime = mount(children)
            let toolkit = Turning()
            runtime.toolkit = toolkit
            let root = try XCTUnwrap(runtime.tree.root)
            let second = try field("second.field", root)

            XCTAssertTrue(KeyboardShortcuts.pressStatedTwice(save, under: root, in: runtime, focused: second))
            XCTAssertEqual(toolkit.turned, secondEnabled ? [.named("second.ruler")] : [], "enabled: \(secondEnabled)")
            XCTAssertFalse(
                KeyboardShortcuts.pressStatedTwice(KeyboardShortcut("g"), under: root, in: runtime, focused: second),
                "stated once: the toolkit's")
            XCTAssertFalse(KeyboardShortcuts.pressStatedTwice(
                KeyboardShortcut("1", modifiers: []), under: root, in: runtime, typing: .words, focused: second),
                "a bare key, the field's")
        }
    }

    /// A shortcut is spelled by its modifiers, then its key.
    func testAShortcutIsSpelledByItsModifiersThenItsKey() {
        XCTAssertEqual(save.description, "primary+s")
        XCTAssertEqual(KeyboardShortcut(.return, modifiers: [.primary, .shift]).description, "primary+shift+return")
    }

    /// A character's key, Space or Return, alone or with Shift, is what a field being typed into takes; held with the
    /// platform's own key or Alt, or another key writing no character, it stays a shortcut there.
    func testABareCharactersShortcutGivesWayToTyping() throws {
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut("1", modifiers: []), to: .words))
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut("a", modifiers: [.shift]), to: .words))
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut(" ", modifiers: []), to: .words), "Space writes one")
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut(.space, modifiers: [.shift]), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut(.space, modifiers: [.primary]), to: .words))
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut(.return, modifiers: []), to: .words))
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut(.return, modifiers: [.shift]), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut(.return), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut("s"), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut("s", modifiers: [.alt]), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut(.f5, modifiers: []), to: .words))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut(.escape, modifiers: []), to: .words))

        let one = KeyboardShortcut("1", modifiers: [])
        let runtime = mount([element("one", .button, one), element("save", .button, save)])
        let root = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(KeyboardShortcuts.stated(under: root), [one, save])
        XCTAssertEqual(KeyboardShortcuts.stated(under: root, typing: .words), [save], "the bare one is the field's")
        XCTAssertFalse(KeyboardShortcuts.press(one, under: root, in: runtime, typing: .words))
    }

    func testDeleteEditsTheFieldBeforeItCanDeleteARecord() throws {
        for shortcut in [KeyboardShortcut(.delete, modifiers: []), KeyboardShortcut(.delete, modifiers: [.shift])] {
            let runtime = mount([element("remove", .button, shortcut)])
            let root = try XCTUnwrap(runtime.tree.root)
            XCTAssertTrue(KeyboardShortcuts.stated(under: root, typing: .words).isEmpty)
            XCTAssertFalse(KeyboardShortcuts.press(shortcut, under: root, in: runtime, typing: .words))
            XCTAssertTrue(KeyboardShortcuts.press(shortcut, under: root, in: runtime, typing: .none))
        }
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut(.delete), to: .words))
    }

    /// While an input method composes words in the field holding the keyboard, every key is the method's - Escape
    /// and the arrows too - but one held with the platform's own key or Alt, which stays a shortcut; with no field
    /// holding the keyboard no key gives way.
    func testEveryKeyGivesWayToWordsBeingComposed() throws {
        let escape = KeyboardShortcut(.escape, modifiers: []), down = KeyboardShortcut(.downArrow, modifiers: [])
        XCTAssertTrue(KeyboardShortcuts.givesWay(escape, to: .composing))
        XCTAssertTrue(KeyboardShortcuts.givesWay(down, to: .composing))
        XCTAssertTrue(KeyboardShortcuts.givesWay(KeyboardShortcut(.f5, modifiers: [.shift]), to: .composing))
        XCTAssertFalse(KeyboardShortcuts.givesWay(save, to: .composing))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut("s", modifiers: [.alt]), to: .composing))
        XCTAssertFalse(KeyboardShortcuts.givesWay(escape, to: .none))
        XCTAssertFalse(KeyboardShortcuts.givesWay(KeyboardShortcut("1", modifiers: []), to: .none))

        var cancel = element("cancel", .button, nil)
        cancel.properties[ButtonContract.role.token] = ButtonRole.cancel.memberValue
        let runtime = mount([cancel, element("save", .button, save)])
        let root = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(KeyboardShortcuts.stated(under: root, typing: .composing), [save], "Escape is the method's")
        XCTAssertFalse(KeyboardShortcuts.press(escape, under: root, in: runtime, typing: .composing))
        XCTAssertFalse(KeyboardShortcuts.pressStatedTwice(escape, under: root, in: runtime, typing: .composing, focused: nil))
        XCTAssertTrue(KeyboardShortcuts.press(save, under: root, in: runtime, typing: .composing))
        XCTAssertTrue(KeyboardShortcuts.press(escape, under: root, in: runtime, typing: .words), "committed, Escape acts")
    }

    /// A button's role gives it a key unless it states one of its own: Return its window's main action, Escape the
    /// way out, none an action destroying something or an ordinary one.
    func testARolesKeyPressesTheButtonUnlessItStatesOne() throws {
        func button(_ id: String, _ role: ButtonRole, _ shortcut: KeyboardShortcut? = nil) -> HostPatch {
            var made = element(id, .button, shortcut)
            made.properties[ButtonContract.role.token] = role.memberValue
            return made
        }
        let returnKey = KeyboardShortcut(.return, modifiers: []), escape = KeyboardShortcut(.escape, modifiers: [])
        let runtime = mount([
            button("save", .primary), button("cancel", .cancel), button("delete", .destructive),
            button("open", .normal),
            button("send", .primary, KeyboardShortcut("s")),
        ])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.stated(under: root), [returnKey, escape, save])
        XCTAssertEqual(KeyboardShortcuts.target(of: returnKey, under: root)?.id, .named("save"))
        XCTAssertEqual(KeyboardShortcuts.target(of: escape, under: root)?.id, .named("cancel"))
        XCTAssertEqual(KeyboardShortcuts.stated(under: root, typing: .words), [escape, save], "Return is the field's")
    }

    /// A bar item written on an arrangement stands with it - in the arrangement's slots, not among its pages - and
    /// its shortcut reaches it, as the chrome shows it.
    func testAnArrangementsBarItemsShortcutReachesIt() throws {
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([element("body", .text, nil)])
        var group = HostPatch(id: .named("window"), type: .toolbarGroup)
        group.children = .arranged([element("account", .toolbarButton, save)])
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        stack.children = .arranged([page, group])
        let runtime = mount([stack])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("account"))
    }

    /// A page beneath a stack's top is out of sight: its shortcuts reach nothing.
    func testAPageBeneathTheTopIsOutOfSight() throws {
        var below = HostPatch(id: .named("below"), type: .page)
        below.children = .arranged([element("hidden", .button, save)])
        var top = HostPatch(id: .named("top"), type: .page)
        top.children = .arranged([element("shown", .button, save)])
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        stack.children = .arranged([below, top])
        let runtime = mount([stack])
        let root = try XCTUnwrap(runtime.tree.root)

        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: root)?.id, .named("shown"))
        XCTAssertEqual(KeyboardShortcuts.stating(save, under: root).map(\.id), [.named("shown")], "one in sight, one beneath it")
    }

    /// A sidebar view's sidebar is out of sight while the split shows none: its shortcuts reach nothing then, and
    /// reach it again once it shows.
    func testAHiddenSidebarIsOutOfSight() throws {
        func tree(_ sidebarShown: Bool) -> HostPatch {
            var sidebar = HostPatch(id: .named("sidebar"), type: .page)
            sidebar.children = .arranged([element("listed", .button, save)])
            var detail = HostPatch(id: .named("detail"), type: .page)
            detail.children = .arranged([element("detailed", .button, save)])
            var split = HostPatch(id: .named("split"), type: .sidebarView)
            split.properties[.showsSidebar] = .bool(sidebarShown)
            split.children = .arranged([sidebar, detail])
            return split
        }
        let hidden = try XCTUnwrap(mount([tree(false)]).tree.root)
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: hidden)?.id, .named("detailed"))
        XCTAssertEqual(KeyboardShortcuts.stating(save, under: hidden).count, 1, "one in sight, one in a hidden sidebar")
        XCTAssertFalse(try XCTUnwrap(hidden.first(id: .named("listed"))).standsInSight)

        let shown = try XCTUnwrap(mount([tree(true)]).tree.root)
        XCTAssertEqual(KeyboardShortcuts.target(of: save, under: shown)?.id, .named("listed"), "the first in sight")
        XCTAssertTrue(try XCTUnwrap(shown.first(id: .named("listed"))).standsInSight)
    }

    /// AN OVERLAY NO WINDOW SHOWS OFFERS NO SHORTCUT: one declared in a closed popover is out of sight with it.
    func testAnUnshownOverlayInAClosedPopoverOffersNoShortcut() throws {
        let open = State(wrappedValue: false)
        Renderer.shared.setApplication(OneWindowApplication {
            Text("Page").popover(isPresented: open.projectedValue) {
                Text("Options").overlays {
                    Button("Save") {}.keyboardShortcut("s").id("hiddenSave")
                }
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
        let shown = ShownWindow()
        _ = shown.show(window, in: runtime.sessionPhases)
        XCTAssertTrue(shown.overlays.isEmpty)

        let button = try XCTUnwrap(window.first(id: .named("hiddenSave")))
        XCTAssertFalse(button.standsInSight,
                       "an overlay the window never collected is in sight")
        XCTAssertNil(KeyboardShortcuts.target(of: save, under: window),
                     "the closed popover took Save through its overlay")
    }

    /// A PANEL A SPLIT SHUT TO NOTHING OFFERS NO SHORTCUT, and offers it again as it opens.
    func testAClosedSplitPanelOffersNoShortcut() throws {
        var initial = SplitViewLayout()
        initial[panel: .text("files"), along: .horizontal] =
            SplitPanelAdjustment(declared: .fill, value: .proportional(0))
        let sizes = State(wrappedValue: initial)
        var saved: [String] = []

        @ViewBuilder func files(_ ready: Bool) -> some View {
            if ready {
                VStack {
                    Button("Save files") { saved.append("files") }
                        .keyboardShortcut("s").id("hiddenSave")
                }
            } else {
                Text("Loading")
            }
        }

        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal, layout: sizes.projectedValue) {
                files(true).id("files").onCreated {}
                Button("Save draft") { saved.append("draft") }
                    .keyboardShortcut("s").id("draft")
            }
            .dividerThickness(8)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
        let owner = try XCTUnwrap(window.first(type: .splitView))
        let split = try XCTUnwrap(owner.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 208, height: 100)
        _ = split.places(in: room)

        XCTAssertEqual(split.slots[0]?.width, 0)
        XCTAssertEqual(KeyboardShortcuts.stating(save, under: window).map(\.id),
                       [.named("draft")],
                       "the closed panel still offered Save")
        XCTAssertTrue(KeyboardShortcuts.press(save, under: window, in: runtime))
        XCTAssertEqual(saved, ["draft"], "Save reached the hidden document")

        saved = []
        XCTAssertTrue(KeyboardShortcuts.pressStatedTwice(
            save, under: window, in: runtime, focused: nil))
        XCTAssertEqual(saved, ["draft"],
                       "the native shortcut must not reach the closed panel")

        sizes.wrappedValue = SplitViewLayout()
        runtime.pump.turn()
        _ = split.places(in: room)
        XCTAssertEqual(KeyboardShortcuts.stating(save, under: window).count, 2)
    }

    /// A SHUT PANEL SPENDS A KEY ONLY WHERE ITS OWN SHUTTING KEEPS A COMMAND FROM IT: under a sheet the key is the sheet's.
    func testAClosedPanelBehindASheetDoesNotConsumeEscape() throws {
        let open = State(wrappedValue: true)
        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal) {
                Button("Cancel") {}
                    .keyboardShortcut(.escape, modifiers: [])
                    .splitLength(.fixed(0))
                Text("Editor")
            }
            .sheet(isPresented: open.projectedValue) {
                Text("Question")
            }
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
        let owner = try XCTUnwrap(window.first(type: .splitView))
        let split = try XCTUnwrap(owner.splitPresentation)
        _ = split.places(in: Rect(x: 0, y: 0, width: 300, height: 100))
        XCTAssertEqual(runtime.tree.presentedSheets(in: window).count, 1)

        let escape = KeyboardShortcut(.escape, modifiers: [])
        XCTAssertTrue(KeyboardShortcuts.stating(escape, under: window).isEmpty)
        XCTAssertFalse(KeyboardShortcuts.pressStatedTwice(
            escape, under: window, in: runtime, focused: nil),
            "a background panel swallowed the sheet's Escape")
    }

    /// A PANEL WITH NOTHING LEFT TO SHOW IS SHUT, though its own margins still take room.
    func testAPanelClosedToItsMarginsOffersNoShortcut() throws {
        var closed = SplitViewLayout()
        closed[panel: .text("files"), along: .horizontal] =
            SplitPanelAdjustment(declared: .fill, value: .proportional(0))
        let sizes = State(wrappedValue: closed)
        var saved: [String] = []

        Renderer.shared.setApplication(OneWindowApplication {
            SplitView(.horizontal, layout: sizes.projectedValue) {
                VStack {
                    Button("Save files") { saved.append("files") }
                        .keyboardShortcut("s").id("hiddenSave")
                }
                .margin(horizontal: 8, vertical: 0)
                .id("files")

                Button("Save draft") { saved.append("draft") }
                    .keyboardShortcut("s").id("draft")
            }
            .dividerThickness(8)
        })
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()

        let window = try XCTUnwrap(runtime.tree.root?.first(type: .window))
        let owner = try XCTUnwrap(window.first(type: .splitView))
        let split = try XCTUnwrap(owner.splitPresentation)
        let room = Rect(x: 0, y: 0, width: 208, height: 100)
        let frames = split.places(in: room)
        let slot = try XCTUnwrap(split.slots[0])
        let child = try XCTUnwrap(frames[0])

        XCTAssertEqual(slot.width, 16)
        XCTAssertEqual(SplitPanePlacement.viewport(
            in: slot, showing: child).width, 0)

        XCTAssertEqual(KeyboardShortcuts.stating(
            save, under: window).map(\.id), [.named("draft")],
            "the margin alone kept the hidden command in sight")

        XCTAssertTrue(KeyboardShortcuts.press(
            save, under: window, in: runtime))
        XCTAssertEqual(saved, ["draft"], "Save reached the hidden document")

        sizes.wrappedValue = SplitViewLayout()
        runtime.pump.turn()
        _ = split.places(in: room)
        XCTAssertEqual(KeyboardShortcuts.stating(save, under: window).count, 2)
    }
}
