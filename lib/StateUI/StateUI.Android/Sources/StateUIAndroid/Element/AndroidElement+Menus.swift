// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Menus: an item's entry, and the context menu a view offers - written from its menu slot as the user asks.
/// Design: docs/design/platforms/android/menus.md
extension AndroidElement {
    /// A menu item or a toolbar item as a menu's item, read as a menu's entry is (`MenuEntry`).
    var menuItem: AndroidMenus.Item {
        let entry = MenuEntry.entry(of: element)
        return AndroidMenus.Item(
            text: entry.title, picture: entry.icon, isEnabled: entry.isEnabled, isDestructive: entry.isDestructive,
            isOn: entry.isOn, shortcut: entry.keyboardShortcut)
    }

    /// Offers the view's context menu while it carries a menu slot: the slot's entries, written as the user
    /// opens it, each item chosen heard by its element.
    /// Design: docs/design/platforms/android/menus.md#a-context-menu
    func configureContextMenu() {
        guard let view else { return }
        guard children.contains(where: { $0.type == .contextMenu }) else { return view.setMenu(nil) }

        view.setMenu { [weak self, weak view] menu in
            guard let self, let view, let slot = children.first(where: { $0.type == .contextMenu }) else { return }
            var items: [AndroidMenus.Choice] = []
            AndroidMenus.fill(menu, view: view, Self.menuEntries(MenuEntry.entries(of: slot.element), items: &items))
            view.onMenuChose = { index in
                guard items.indices.contains(index) else { return }
                items[index].choose()
            }
        }
    }

    /// Gives a button holding a menu its menu: its entries written as it opens, each item chosen heard by its element.
    func configureButtonMenu() {
        guard let button = view as? AndroidButtonView else { return }
        button.opensContextMenuHeld = { [weak self] in self.map { ButtonMenu.opensContextMenuHeld($0.element) } ?? false }
        button.setMenu(ButtonMenu.opening(of: element), showsArrow: ButtonMenu.showsArrow(element)) {
            [weak self, weak button] menu in
            guard let self, let button else { return }
            var items: [AndroidMenus.Choice] = []
            AndroidMenus.fill(menu, view: button, Self.menuEntries(ButtonMenu.entries(of: element), items: &items))
            button.onMenuChose = { index in
                guard items.indices.contains(index) else { return }
                items[index].choose()
            }
        }
    }

    /// The entries the host layer walks, each item's element appended to `items` in the order the menu numbers
    /// them and told its place there; a picker's group a group of its own, its rows checked as one, each row's place
    /// told to the picker. Android's menus draw no pictures.
    static func menuEntries(_ entries: [MenuEntry], items: inout [AndroidMenus.Choice]) -> [AndroidMenus.Entry] {
        var written: [AndroidMenus.Entry] = []
        // A picker's group stands as a group of its own: the entry after it starts another.
        var afterGroup = false
        for entry in entries {
            if afterGroup, entry.kind != .separator { written.append(.separator) }
            afterGroup = false
            switch entry.kind {
            case .item:
                guard let element = entry.element else { written.append(.separator); continue }
                element.android.menuPlace = items.count
                items.append(AndroidMenus.Choice(element: element))
                written.append(.item(AndroidMenus.Item(
                    text: entry.title, isEnabled: entry.isEnabled, isDestructive: entry.isDestructive,
                    isOn: entry.isOn, shortcut: entry.keyboardShortcut)))
            case .submenu:
                written.append(.menu(entry.title, isEnabled: entry.isEnabled, menuEntries(entry.entries, items: &items)))
            case .separator:
                written.append(.separator)
            case .choices:
                if let last = written.last, last != .separator { written.append(.separator) }
                entry.element?.android.menuRowPlaces = []
                written += menuEntries(entry.entries, items: &items)
                afterGroup = true
            // Android's menus head no section: the line before stands, the words are left out.
            case .heading:
                MenuEntry.headingsLeftOut(on: "Android")
            case .option(let option):
                guard let element = entry.element else { continue }
                element.android.menuRowPlaces.append(items.count)
                items.append(AndroidMenus.Choice(element: element, row: option))
                written.append(.item(AndroidMenus.Item(
                    text: entry.title, isEnabled: entry.isEnabled, isOn: entry.isOn, isRow: true)))
            }
        }
        return written
    }
}
