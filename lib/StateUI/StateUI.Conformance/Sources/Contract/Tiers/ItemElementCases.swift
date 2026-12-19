// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The cases every item a user chooses from is held to - a menu's, a toolbar's, an action or a setting: out of reach
/// itself or with its branch it is chosen by nothing, its shortcut chooses it, and it stands with the words and icon
/// the tree gives it. The families of the tiers it wears take up the cases proving their members.
enum ItemElementCases {
    /// The items: every element `ItemElement` describes.
    static let items: [String] = [MenuItemContract.nodeType, MenuToggleContract.nodeType, ToolbarButtonContract.nodeType,
        ToolbarToggleContract.nodeType].map { $0.name }

    /// Every case written for the items, each made for every item.
    @MainActor static var written: [ConformanceCase] {
        items.flatMap { element in
            [
                chosen(element),
                outOfReachWithItsBranch(element),
                MemberCases.holds(TextElementContract.text, on: element, "Copy", then: "Duplicate"),
                MemberCases.holds(IconElementContract.icon, on: element, "test_dot.png", then: "test_wide.png"),
                MemberCases.holds(EnabledElementContract.isEnabled, on: element, true, then: false),
                MemberCases.holds(
                    ShortcutElementContract.keyboardShortcut, on: element, KeyboardShortcut("s"),
                    then: KeyboardShortcut("s", modifiers: [.primary, .shift])),
                chosenByItsShortcut(element),
                givesWayToTyping(element),
            ]
        } + following.flatMap(outOfReachByItsState) + ["MenuItem", "MenuToggle"].flatMap { [chosenInAButtonsMenuByItsShortcut($0, inSheet: false),
                                                     chosenInAButtonsMenuByItsShortcut($0, inSheet: true)] }
    }

    /// The items an author enables from a state: a menu's command and setting, a bar's action and setting.
    static let following: [String] = [MenuItemContract.nodeType, MenuToggleContract.nodeType,
        ToolbarButtonContract.nodeType, ToolbarToggleContract.nodeType].map { $0.name }

    /// What tells an item of `element`'s kind was chosen: an action's click, a setting's turn.
    static func choosing(_ element: String) -> VerdictSubject {
        switch element {
        case "MenuToggle", "ToolbarToggle": VerdictSubject(ToggleElementContract.toggled, on: element)
        default: VerdictSubject(ClickElementContract.clicked, on: element)
        }
    }

    /// An item chosen runs its handler; out of reach, it runs nothing.
    @MainActor
    static func chosen(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).anItemChosenRunsItsHandlerUnlessOutOfReach", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: element),
        ], needs: [choosing(element)]) { s in
            let heard = Received<String>()
            s.start {
                Chosen.page(element) { enabled in
                    (enabled ? "on" : "off", { @MainActor in heard.values.append(enabled ? "on" : "off") })
                }
            }

            try s.perform(.activate, on: s.element("on"))
            s.settle { heard.values == ["on"] }
            try? s.perform(.activate, on: s.element("off"))
            s.turn()
            s.expect(heard.values, ["on"], "the item out of reach ran nothing")
        }
    }

    /// An item declared in a branch the tree disables is out of reach - it stands disabled and runs nothing - and is
    /// in reach again as the branch is enabled.
    @MainActor
    static func outOfReachWithItsBranch(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).anItemInADisabledBranchIsOutOfReach", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), choosing(element)]) { s in
            let heard = Received<String>()
            let enabled = State(wrappedValue: false)
            s.start {
                Chosen.branch(element, enabled: enabled.wrappedValue,
                              beside: Button("Enable") { enabled.wrappedValue = true }.id("change")) {
                    heard.values.append("item")
                }
            }
            try s.settle { try s.held(EnabledElementContract.isEnabled, on: s.element("item")) == false }
            s.expect(try s.held(EnabledElementContract.isEnabled, on: s.element("item")), false, "disabled with it")
            try? s.perform(.activate, on: s.element("item"))
            s.turn()
            s.expect(heard.values, [], "out of reach, it ran nothing")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(EnabledElementContract.isEnabled, on: s.element("item")) == true }
            s.expect(try s.held(EnabledElementContract.isEnabled, on: s.element("item")), true, "enabled with it")
            try s.perform(.activate, on: s.element("item"))
            s.settle { heard.values == ["item"] }
            s.expect(heard.values, ["item"], "in reach, it runs its handler")
        }
    }

    /// An item its own state disables - written as an author writes it in its place - stands disabled after the
    /// item is built and runs nothing, and is in reach again as the state turns: a menu's entry in a view's menu, a
    /// button's menu and the page's menu, and a bar's item on the bar, behind its overflow, at the page's foot and in
    /// a group.
    @MainActor
    static func outOfReachByItsState(_ element: String) -> [ConformanceCase] {
        guard element.hasPrefix("Menu") else {
            return BarItemPlace.allCases.map { place in
                following(element, place.name, needs: [], shown: place.shown, place.bar)
            }
        }
        return MenuPlace.allCases.map { place in
            following(element, place.name, needs: [place.holder], shown: ("Item", "!Item"), place.menu)
        }
    }

    /// The case `outOfReachByItsState(_:)` makes, in the place `named`, the item read as `read` gives it - `shown`
    /// while it can be chosen and while it cannot.
    @MainActor
    private static func following(
        _ element: String, _ named: String, needs holders: [VerdictSubject], shown: (on: String, off: String),
        _ read: @escaping @MainActor (CaseHarness) throws -> String
    ) -> ConformanceCase {
        ConformanceCase("\(element).anItemItsStateDisablesIsOutOfReach\(named)", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: element),
        ], needs: holders + [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), choosing(element)]) { s in
            let heard = Received<String>()
            let enabled = State(wrappedValue: true)
            s.start {
                Chosen.following(element, named, enabled.projectedValue,
                                 beside: Button("Turn") { enabled.wrappedValue.toggle() }.id("change")) {
                    heard.values.append("item")
                }
            }
            try s.settle { try read(s) == shown.on }
            try s.perform(.activate, on: s.element("change"))
            try s.settle { try read(s) == shown.off }
            s.expect(try read(s), shown.off, "disabled by its state")
            try? s.perform(.activate, on: s.element("item"))
            s.turn()
            s.expect(heard.values, [], "out of reach, it ran nothing")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try read(s) == shown.on }
            s.expect(try read(s), shown.on, "enabled by it again")
            try s.perform(.activate, on: s.element("item"))
            s.settle { heard.values == ["item"] }
            s.expect(heard.values, ["item"], "in reach, it runs its handler")
        }
    }
}

/// Where a bar's item stands: on the bar, behind its overflow, at the page's foot, in a group, in a toolbar standing
/// in the page's content - its name in a case's, how the bar is read and what it shows while the item can be chosen
/// and while it cannot.
enum BarItemPlace: CaseIterable {
    case onTheBar, behindTheOverflow, atTheFoot, inAGroup, inAToolbar

    var name: String {
        switch self {
        case .onTheBar: "OnTheBar"
        case .behindTheOverflow: "BehindTheOverflow"
        case .atTheFoot: "AtTheFoot"
        case .inAGroup: "InAGroup"
        case .inAToolbar: "InAToolbar"
        }
    }

    var shown: (on: String, off: String) {
        self == .behindTheOverflow ? ("|item", "|!item") : ("[item]|", "[!item]|")
    }

    /// The bar holding the item, as its reader meets it.
    @MainActor
    func bar(_ s: CaseHarness) throws -> String {
        if self == .inAToolbar { return reading(try s.toolbar(s.element("toolbar"))) }
        return reading(try s.bar(of: try shownPage(s), at: self == .atTheFoot ? .bottom : .top))
    }
}

/// Where a menu's entry stands: a view's menu, a button's menu, the page's menu - its name in a case's, what holds
/// it, and how the menu holding it is read.
enum MenuPlace: CaseIterable {
    case aViewsMenu, aButtonsMenu, thePagesMenu

    var name: String {
        switch self {
        case .aViewsMenu: "InAViewsMenu"
        case .aButtonsMenu: "InAButtonsMenu"
        case .thePagesMenu: "InThePagesMenu"
        }
    }

    var holder: VerdictSubject {
        switch self {
        case .aViewsMenu: VerdictSubject(ContextMenuContract.self)
        case .aButtonsMenu: VerdictSubject(ButtonMenuContract.self)
        case .thePagesMenu: VerdictSubject(MenuBarContract.self)
        }
    }

    /// The menu holding the entries, read as the driver writes one - the page's without its menu's name.
    @MainActor
    func menu(_ s: CaseHarness) throws -> String {
        switch self {
        case .aViewsMenu: return try s.menu(of: s.element("holder"))
        case .aButtonsMenu: return try s.buttonMenu(of: s.element("holder"))
        case .thePagesMenu:
            let bar = try s.menu(of: s.element(ofType: WindowContract.nodeType))
            return bar.hasPrefix("File[") && bar.hasSuffix("]") ? String(bar.dropFirst(5).dropLast()) : bar
        }
    }

    /// `entries` standing in this place, `beside` them on the page.
    @MainActor
    func holding(_ entries: @escaping @MainActor () -> MenuEntries, beside: some View) -> AnyView {
        switch self {
        case .aViewsMenu:
            return AnyView(VStack { Beside([Text("Page"), beside]); Text("Row").contextMenu(entries).id("holder") })
        case .aButtonsMenu:
            return MenuButtons.standing(ButtonContract.nodeType.name, "Holder", entries: entries, beside: [beside])
        case .thePagesMenu:
            return AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { Beside([Text("Page"), beside]) }.menuBar { Menu("File", items: entries) }
            } destination: { _ in Text("Note") })
        }
    }
}

extension ItemElementCases {
    /// A shortcut chooses the item stating it while its window is in front - a bar's item, a menu bar's entry - and
    /// one out of reach nothing; a context menu's entry only shows its shortcut, and a press chooses nothing.
    @MainActor
    static func chosenByItsShortcut(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aShortcutChoosesTheItemInItsWindow", proves: [
            VerdictSubject(ShortcutElementContract.keyboardShortcut, on: element),
        ], needs: [choosing(element)]) { s in
            let heard = Received<String>()
            s.start { Shortcuts.page(element, heard: heard) }

            try s.perform(.pressKeys(KeyboardShortcut("s", modifiers: [.primary, .shift])), on: s.element("save"))
            s.settle { heard.values == ["save"] }
            s.expect(heard.values, ["save"], "the shortcut chooses its item")

            try s.perform(.pressKeys(KeyboardShortcut("o")), on: s.element("open"))
            s.turn()
            s.expect(heard.values, ["save"], "an item out of reach is chosen by nothing")
            guard element.hasPrefix("Menu") else { return }

            try s.perform(.pressKeys(KeyboardShortcut("c")), on: s.element("copy"))
            s.turn()
            s.expect(heard.values, ["save"], "a context menu's entry only shows its shortcut")
        }
    }

    /// A shortcut chooses an entry of a button's menu, as it chooses a menu bar's, while an editor holds the keyboard:
    /// one with the platform's own key, and Escape alone, which writes nothing - on a page, and on a sheet over it.
    @MainActor
    static func chosenInAButtonsMenuByItsShortcut(_ element: String, inSheet: Bool) -> ConformanceCase {
        ConformanceCase("\(element).aShortcutChoosesTheEntryOfAButtonsMenu\(inSheet ? "InASheet" : "")", proves: [
            VerdictSubject(ShortcutElementContract.keyboardShortcut, on: element),
        ], needs: [
            choosing(element),
            VerdictSubject(FocusElementContract.focus, on: "TextEditor"),
        ]) { s in
            let heard = Received<String>()
            @MainActor @ViewBuilder func page() -> some View {
                VStack {
                    TextEditor("").id("editor")
                    Menu("More") {
                        if element == "MenuToggle" {
                            MenuToggle("Save", isOn: false).keyboardShortcut("s", modifiers: [.primary, .shift])
                                .onToggled { _ in heard.values.append("save") }.id("save")
                            MenuToggle("Back", isOn: false).keyboardShortcut(.escape, modifiers: [])
                                .onToggled { _ in heard.values.append("back") }.id("back")
                        } else {
                            Button("Save") { heard.values.append("save") }
                                .keyboardShortcut("s", modifiers: [.primary, .shift]).id("save")
                            Button("Back") { heard.values.append("back") }.keyboardShortcut(.escape, modifiers: [])
                                .id("back")
                        }
                    }
                    .id("more")
                }
            }
            s.start {
                if inSheet {
                    Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { page() }
                } else {
                    page()
                }
            }
            s.settle { (try? s.element("editor")) != nil }
            let editor = try s.element("editor")

            try s.perform(.focus, on: editor)
            try s.settle { try s.focused(editor) }
            try s.perform(.pressKeys(KeyboardShortcut("s", modifiers: [.primary, .shift])), on: s.element("save"))
            s.settle { heard.values == ["save"] }
            s.expect(heard.values, ["save"], "the shortcut chooses the entry of the button's menu")
            // A sheet's own Escape is the platform's to decide: the sheet takes the shortcut with the platform's key.
            guard !inSheet else { return }

            try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: s.element("back"))
            s.settle { heard.values == ["save", "back"] }
            s.expect(heard.values, ["save", "back"], "Escape alone chooses it while the editor holds the keyboard")
        }
    }

    /// A key held alone is the character a field being typed into writes, not the item's shortcut.
    @MainActor
    static func givesWayToTyping(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aBareShortcutGivesWayToAFieldBeingTypedInto", proves: [
            VerdictSubject(ShortcutElementContract.keyboardShortcut, on: element),
        ], needs: [
            choosing(element),
            VerdictSubject(FocusElementContract.focus, on: "TextField"),
        ]) { s in
            let heard = Received<String>()
            s.start { Shortcuts.page(element, heard: heard) }
            let field = try s.element("field")

            try s.perform(.focus, on: field)
            try s.settle { try s.focused(field) }
            try s.perform(.pressKeys(KeyboardShortcut("1", modifiers: [])), on: s.element("one"))
            s.turn()
            s.expect(heard.values, [], "the key is the field's, the item stays as it was")
        }
    }
}

/// A page with items of one kind stating shortcuts, each where an application puts it: "Save" on ⌘⇧S or Ctrl+Shift+S,
/// "Open" out of reach on ⌘O, "One" on 1 alone beside a field - for a menu's entry on the window's menu bar - and a
/// context menu's "Copy" on ⌘C beside them.
@MainActor
enum Shortcuts {
    static func page(_ element: String, heard: Received<String>) -> AnyView {
        let content = VStack {
            Text("Page").id("page")
            TextField("").id("field")
            if element == "MenuItem" {
                Text("Row").contextMenu {
                    Button("Copy") { heard.values.append("copy") }.keyboardShortcut("c").id("copy")
                }
                .id("row")
            }
            if element == "MenuToggle" {
                Text("Row").contextMenu {
                    MenuToggle("Copy", isOn: false).keyboardShortcut("c")
                        .onToggled { _ in heard.values.append("copy") }.id("copy")
                }
                .id("row")
            }
        }
        if element == "ToolbarToggle" {
            let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                content.toolbar {
                    ToolbarToggle("Save", isOn: false).keyboardShortcut("s", modifiers: [.primary, .shift])
                        .onToggled { _ in heard.values.append("save") }.id("save")
                    ToolbarToggle("Open", isOn: false).keyboardShortcut("o").isEnabled(false)
                        .onToggled { _ in heard.values.append("open") }.id("open")
                    ToolbarToggle("One", isOn: false).keyboardShortcut("1", modifiers: [])
                        .onToggled { _ in heard.values.append("one") }.id("one")
                }
            } destination: { _ in Text("Pushed") }
            return AnyView(stack)
        }
        if element == "ToolbarButton" {
            let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                content.toolbar {
                    ToolbarButton("Save").keyboardShortcut("s", modifiers: [.primary, .shift])
                        .onClicked { heard.values.append("save") }.id("save")
                    ToolbarButton("Open").keyboardShortcut("o").isEnabled(false)
                        .onClicked { heard.values.append("open") }.id("open")
                    ToolbarButton("One").keyboardShortcut("1", modifiers: [])
                        .onClicked { heard.values.append("one") }.id("one")
                }
            } destination: { _ in Text("Pushed") }
            return AnyView(stack)
        }
        let toggles = element == "MenuToggle"
        let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            content.menuBar {
                Menu("File") {
                    if toggles {
                        MenuToggle("Save", isOn: false).keyboardShortcut("s", modifiers: [.primary, .shift])
                            .onToggled { _ in heard.values.append("save") }.id("save")
                        MenuToggle("Open", isOn: false).keyboardShortcut("o").isEnabled(false)
                            .onToggled { _ in heard.values.append("open") }.id("open")
                        MenuToggle("One", isOn: false).keyboardShortcut("1", modifiers: [])
                            .onToggled { _ in heard.values.append("one") }.id("one")
                    } else {
                        Button("Save") { heard.values.append("save") }.keyboardShortcut("s", modifiers: [.primary, .shift]).id("save")
                        Button("Open") { heard.values.append("open") }.keyboardShortcut("o").isEnabled(false).id("open")
                        Button("One") { heard.values.append("one") }.keyboardShortcut("1", modifiers: []).id("one")
                    }
                }
            }
        } destination: { _ in Text("Pushed") }
        return AnyView(stack)
    }
}

/// Two items of one kind - one in reach, one out of it - each on the page where an application puts it.
@MainActor
enum Chosen {
    /// A page with an item of `element`'s kind in reach and one out of it, each named and heard as `item` says.
    static func page(
        _ element: String, _ item: @escaping @MainActor (Bool) -> (String, @MainActor () -> Void)
    ) -> AnyView {
        // Chosen by name, so held as `any View` and handed on as its node.
        AnyView(chosen(element, item))
    }

    /// The page `page(_:_:)` shows, chosen by name.
    private static func chosen(
        _ element: String, _ item: @escaping @MainActor (Bool) -> (String, @MainActor () -> Void)
    ) -> any View {
        let (on, off) = (item(true), item(false))
        if element == "ToolbarToggle" {
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(toggles: {
                    [
                        ToolbarToggle(on.0, isOn: false).onToggled { _ in on.1() }.id(on.0),
                        ToolbarToggle(off.0, isOn: false).isEnabled(false).onToggled { _ in off.1() }.id(off.0),
                    ]
                })
            } destination: { _ in Text("Pushed") }
        }
        if element == "ToolbarButton" {
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage {
                    [
                        ToolbarButton(on.0).onClicked { on.1() }.id(on.0),
                        ToolbarButton(off.0).isEnabled(false).onClicked { off.1() }.id(off.0),
                    ]
                }
            } destination: { _ in Text("Pushed") }
        }
        if element == "MenuToggle" {
            return VStack {
                Text("Row").contextMenu {
                    MenuToggle(on.0, isOn: false).onToggled { _ in on.1() }.id(on.0)
                    MenuToggle(off.0, isOn: false).isEnabled(false).onToggled { _ in off.1() }.id(off.0)
                }.id("row")
            }
        }
        return VStack {
            Text("Row").contextMenu {
                Button(on.0) { on.1() }.id(on.0)
                Button(off.0) { off.1() }.isEnabled(false).id(off.0)
            }.id("row")
        }
    }

    /// A page with an item of `element`'s kind, found by the id "item" and heard by `heard`, declared in a branch
    /// `enabled` says, `beside` it out of the branch.
    static func branch(
        _ element: String, enabled: Bool, beside: some View, _ heard: @escaping @MainActor () -> Void
    ) -> AnyView {
        let branch: any View = switch element {
        case "ToolbarButton":
            VStack { Text("Branch") }.toolbar { ToolbarButton("Item").onClicked { heard() }.id("item") }
        case "MenuToggle":
            VStack {
                Text("Row").contextMenu { MenuToggle("Item", isOn: false).onToggled { _ in heard() }.id("item") }.id("row")
            }
        case "ToolbarToggle":
            VStack { Text("Branch") }.toolbar { ToolbarToggle("Item", isOn: false).onToggled { _ in heard() }.id("item") }
        default:
            VStack { Text("Row").contextMenu { Button("Item") { heard() }.id("item") }.id("row") }
        }
        let page = VStack { Beside([Text("Page"), AnyView(branch).isEnabled(enabled), beside]) }
        guard element.hasPrefix("Toolbar") else { return AnyView(page) }
        // An item on a bar stands on a page in a navigation stack.
        let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) { page } destination: { _ in Text("Pushed") }
        return AnyView(stack)
    }

    /// A page with an item of `element`'s kind enabled by `enabled`, found by the id "item" and heard by `heard`,
    /// written as an author writes it there - a `Button` or a `Toggle` - in the menu place `named` or on a bar,
    /// `beside` it.
    static func following(
        _ element: String, _ named: String, _ enabled: Binding<Bool>, beside: some View,
        _ heard: @escaping @MainActor () -> Void
    ) -> AnyView {
        guard let place = MenuPlace.allCases.first(where: { $0.name == named }) else {
            let page = VStack { Beside([Text("Page"), beside]) }
            let bar: any View
            if element == "ToolbarToggle" {
                let toggle = Toggle("Item", isOn: false).isEnabled(enabled).onToggled { _ in heard() }.id("item")
                bar = switch BarItemPlace.allCases.first(where: { $0.name == named }) ?? .onTheBar {
                case .onTheBar: page.toolbar { toggle }
                case .behindTheOverflow: page.toolbar { toggle.placement(at: .overflow) }
                case .atTheFoot: page.toolbar(.bottom) { toggle }
                case .inAGroup: page.toolbar { ToolbarGroup { toggle } }
                case .inAToolbar: VStack { page; Toolbar { toggle }.id("toolbar") }
                }
            } else {
                let button = Button("Item") { heard() }.isEnabled(enabled).id("item")
                bar = switch BarItemPlace.allCases.first(where: { $0.name == named }) ?? .onTheBar {
                case .onTheBar: page.toolbar { button }
                case .behindTheOverflow: page.toolbar { button.placement(at: .overflow) }
                case .atTheFoot: page.toolbar(.bottom) { button }
                case .inAGroup: page.toolbar { ToolbarGroup { button } }
                case .inAToolbar: VStack { page; Toolbar { button }.id("toolbar") }
                }
            }
            return AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                AnyView(bar)
            } destination: { _ in Text("Pushed") })
        }
        if element == "MenuToggle" {
            return place.holding({
                MenuBuilder.buildExpression(Toggle("Item", isOn: false).isEnabled(enabled).onToggled { _ in heard() }.id("item"))
            }, beside: beside)
        }
        return place.holding({
            MenuBuilder.buildExpression(Button("Item") { heard() }.isEnabled(enabled).id("item"))
        }, beside: beside)
    }
}
