// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A menu as GTK's menus hold one: the host layer's walk of its entries (`MenuEntry`) as a `GMenu` - the entries
/// between two separators a section, a submenu a link - each item an action of the group the menu hands the widget
/// it stands on, enabled where the item can be chosen; an item standing checked or not an action with a state,
/// which GTK draws with its check; a picker's group one action whose state is the selected row, each row targeting
/// its option, which GTK draws as a choice of one. GNOME's menus show words alone: no picture, no warning.
/// Design: docs/design/platforms/gtk/pages.md#menus
@MainActor
final class GTKMenu {
    /// Where a menu stands, which names the group its actions stand under on the widget they are handed to: GTK finds
    /// an item's action by that name, so two menus on one widget - a button's own and its context menu - stand apart.
    enum Place: String {
        case button = "stateui-button"
        case context = "stateui-context"
        case main = "stateui-main"
    }

    /// The name of the group its actions stand under on the widget they are handed to.
    let group: String

    /// The model, held until the menu goes.
    let model: OpaquePointer

    /// The actions its items run, by name.
    let actions: UnsafeMutablePointer<GSimpleActionGroup>

    /// Each item's element, by its action's name.
    private(set) var items: [String: () -> MountedElement?] = [:]

    /// The action's name of each of the Edit menu's own entries, by what it does.
    private(set) var edits: [EditCommand: String] = [:]

    /// The numbers its actions' signals carry.
    private var numbers: [Int64] = []

    /// The numbers its own Edit entries' signals carry.
    private var editNumbers: [Int64] = []

    /// The numbers its pickers' groups' signals carry.
    private var rowNumbers: [Int64] = []

    /// What the menu draws: its entries' kinds, captions and whether each can be chosen, in order.
    private(set) var drawn: [String] = []

    /// The elements its items run, in order.
    private var runs: [ObjectIdentifier?] = []

    /// Whether each item stands checked, in order; nil for one standing neither way.
    private var checks: [Bool?] = []

    /// How many submenus it holds, each with the action it opens by.
    private var submenus = 0

    /// Whether the menu holds no entries.
    var isEmpty: Bool { drawn.isEmpty }

    /// Runs as an item is chosen, before its element hears it: what stands open around the menu closes.
    var onChosen: (() -> Void)?

    /// The menu of `entries`, standing at `place`.
    init(_ entries: [MenuEntry], at place: Place) {
        group = place.rawValue
        model = g_menu_new()
        actions = g_simple_action_group_new()!
        add(entries, to: model)
    }

    isolated deinit {
        for number in numbers { Self.chosen.release(number) }
        for number in editNumbers { Self.edited.release(number) }
        for number in rowNumbers { Self.rowChosen.release(number) }
        g_object_unref(UnsafeMutableRawPointer(model))
        g_object_unref(UnsafeMutableRawPointer(actions))
    }

    /// The name of `element`'s action, its own in whatever menu it is written: GTK finds an action by its name as it is
    /// chosen, and another entry come before it must not take the choice.
    private static func name(_ kind: String, of element: MountedElement) -> String { "\(kind)\(element.mount)" }

    /// Whether the menu stands as `other` does: the same entries, captions and items that can be chosen, each run by
    /// the same element.
    func stands(like other: GTKMenu?) -> Bool {
        drawn == other?.drawn && runs == other?.runs && checks == other?.checks
    }

    /// Adds `entries` to `menu`, a section between each two separators - one a heading starts labelled with its
    /// words, which GTK shows over it.
    private func add(_ entries: [MenuEntry], to menu: OpaquePointer) {
        let sections = entries.split(omittingEmptySubsequences: true) { $0.kind == .separator }
        for (index, section) in sections.enumerated() {
            if index > 0 { drawn.append("-") }
            let heading = section.first.flatMap { $0.kind == .heading ? $0 : nil }
            let parted = sections.count > 1 || heading != nil
            let part = parted ? g_menu_new()! : menu
            if let heading { drawn.append("#" + heading.title) }
            for entry in section.dropFirst(heading == nil ? 0 : 1) { add(entry, to: part) }
            guard parted else { continue }
            if let element = heading?.element {
                headings[ObjectIdentifier(element)] = (menu, g_menu_model_get_n_items(g_menu_model(menu)))
            }
            g_menu_append_section(menu, heading?.title, g_menu_model(part))
            g_object_unref(UnsafeMutableRawPointer(part))
        }
    }

    /// Each heading's section, by its element: the model holding it and its place there.
    private(set) var headings: [ObjectIdentifier: (model: OpaquePointer, index: Int32)] = [:]

    /// Adds an item, a submenu holding its own entries, or a picker's group.
    private func add(_ entry: MenuEntry, to menu: OpaquePointer) {
        switch entry.kind {
        case .choices: return addChoices(entry, to: menu)
        // A line parts sections and a heading labels one before an entry is added; a row stands only in its group.
        case .separator, .option, .heading: return
        case .item, .submenu: break
        }
        drawn.append((entry.isEnabled ? "" : "!") + entry.title + (entry.keyboardShortcut.map { " \($0)" } ?? "")
            + (entry.kind == .submenu ? "[" : ""))
        if entry.kind == .submenu {
            let submenu = g_menu_new()!
            add(entry.entries, to: submenu)
            drawn.append("]")
            // A submenu out of reach is one whose action - the one GTK tracks it open by - cannot run.
            let name = entry.element.map { Self.name("s", of: $0) } ?? "s-\(submenus)"
            submenus += 1
            let opens = g_simple_action_new_stateful(name, nil, g_variant_new_boolean(0))!
            g_simple_action_set_enabled(opens, entry.isEnabled ? 1 : 0)
            g_action_map_add_action(OpaquePointer(actions), opens)
            g_object_unref(UnsafeMutableRawPointer(opens))
            let item = g_menu_item_new_submenu(entry.title, g_menu_model(submenu))!
            g_menu_item_set_attribute_value(item, "submenu-action", g_variant_new_string(group + "." + name))
            g_menu_append_item(menu, item)
            g_object_unref(UnsafeMutableRawPointer(item))
            g_object_unref(UnsafeMutableRawPointer(submenu))
            return
        }
        let name = entry.element.map { Self.name("e", of: $0) } ?? "e-\(runs.count)"
        checks.append(entry.isOn)
        let action = entry.isOn.map { g_simple_action_new_stateful(name, nil, g_variant_new_boolean($0 ? 1 : 0))! }
            ?? g_simple_action_new(name, nil)!
        g_simple_action_set_enabled(action, entry.isEnabled ? 1 : 0)
        let element = entry.element
        runs.append(element.map(ObjectIdentifier.init))
        if let command = entry.edit {
            // The Edit menu's own entry acts on the words the user typed into in the window the menu stands in.
            edits[command] = name
            let number = Self.edited.hold(command)
            editNumbers.append(number)
            connectSignal(UnsafeMutableRawPointer(action), "activate", number: number) {
                (_: UnsafeMutableRawPointer?, _: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated {
                    guard let command = GTKMenu.edited.find(viewNumber(data)) else { return }
                    GTKEditCommands.perform(command, in: GTKRuntime.shared?.userWindow)
                }
            }
        } else {
            items[name] = { [weak element] in element }
            let number = Self.chosen.hold { [weak self, weak element] in
                self?.onChosen?()
                element?.gtk.choose()
            }
            numbers.append(number)
            connectSignal(UnsafeMutableRawPointer(action), "activate", number: number) {
                (_: UnsafeMutableRawPointer?, _: UnsafeMutableRawPointer?, data: gpointer?) in
                MainActor.assumeIsolated { GTKMenu.chosen.find(viewNumber(data))?() }
            }
        }
        g_action_map_add_action(OpaquePointer(actions), action)
        g_object_unref(UnsafeMutableRawPointer(action))
        let item = g_menu_item_new(entry.title, group + "." + name)!
        if let shortcut = entry.keyboardShortcut {
            // Shown beside the words; the keys themselves are the window's (`GTKWindowShortcuts`).
            let spelled = GTKShortcuts.spelled(shortcut)
            let accelerator = gtk_accelerator_name(spelled.keyval, spelled.modifiers)!
            g_menu_item_set_attribute_value(item, "accel", g_variant_new_string(accelerator))
            g_free(accelerator)
        }
        g_menu_append_item(menu, item)
        g_object_unref(UnsafeMutableRawPointer(item))
    }

    /// Adds a picker's group: its rows items of one action whose state is the selected row's target, each row targeting
    /// its option - its value's number and its place - which GTK draws as a choice of one. GTK leaves the
    /// state to the action's handler, so the check stands where the tree says.
    private func addChoices(_ entry: MenuEntry, to menu: OpaquePointer) {
        guard let picker = entry.element else { return }
        let rows = entry.entries.compactMap { row -> (MenuEntry, MenuOption)? in
            guard case .option(let option) = row.kind else { return nil }
            return (row, option)
        }
        let selected = rows.first { $0.0.isOn == true }.map { Self.target($0.1) } ?? ""
        let name = Self.name("c", of: picker)
        let type = g_variant_type_new("s")
        let action = g_simple_action_new_stateful(
            name, type, g_variant_new_string(selected))!
        g_variant_type_free(type)
        g_simple_action_set_enabled(action, entry.isEnabled ? 1 : 0)
        items[name] = { [weak picker] in picker }
        drawn.append("{")
        for (row, option) in rows {
            drawn.append("\(option.number):" + (row.isEnabled ? "" : "!") + row.title)
            runs.append(ObjectIdentifier(picker))
            checks.append(row.isOn)
            let item = g_menu_item_new(row.title, nil)!
            g_menu_item_set_action_and_target_value(item, group + "." + name, g_variant_new_string(Self.target(option)))
            g_menu_append_item(menu, item)
            g_object_unref(UnsafeMutableRawPointer(item))
        }
        drawn.append("}")
        let number = Self.rowChosen.hold { [weak self, weak picker] option in
            self?.onChosen?()
            picker?.gtk.choose(option)
        }
        rowNumbers.append(number)
        connectSignal(UnsafeMutableRawPointer(action), "activate", number: number) {
            (_: UnsafeMutableRawPointer?, parameter: UnsafeMutableRawPointer?, data: gpointer?) in
            MainActor.assumeIsolated {
                guard let parameter,
                      let option = GTKMenu.option(String(cString: g_variant_get_string(OpaquePointer(parameter), nil)))
                else { return }
                GTKMenu.rowChosen.find(viewNumber(data))?(option)
            }
        }
        g_action_map_add_action(OpaquePointer(actions), action)
        g_object_unref(UnsafeMutableRawPointer(action))
    }

    /// The target a row of a picker's group carries: the number of the value it was shown for, and its place.
    static func target(_ option: MenuOption) -> String {
        "\(option.number):\(option.index)"
    }

    /// The row a target names; nil for one naming none.
    static func option(_ target: String) -> MenuOption? {
        let parts = target.split(separator: ":")
        guard parts.count == 2, let number = Int(parts[0]), let index = Int(parts[1]) else { return nil }
        return MenuOption(index: index, number: number)
    }

    /// What choosing a row of each picker's group runs, by the number its action's signal carries.
    private static let rowChosen = NumberedTable<(MenuOption) -> Void>()

    /// What choosing each item runs, by the number its action's signal carries, one across the process.
    private static let chosen = NumberedTable<() -> Void>()

    /// What each of the Edit menu's own entries does, by the number its action's signal carries.
    private static let edited = NumberedTable<EditCommand>()
}

/// The model of a `GMenu`, as GTK's menus take it.
func g_menu_model(_ menu: OpaquePointer) -> UnsafeMutablePointer<GMenuModel> {
    UnsafeMutablePointer<GMenuModel>(menu)
}
