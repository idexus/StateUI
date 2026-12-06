// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view's context menu on GTK: the menu its element declares, offered again as its entries change.
/// Design: docs/design/platforms/gtk/pages.md#menus
extension GTKElement {
    /// Offers the menu a context menu declares on the view it stands on: the view this element is, or the one a menu
    /// or an entry of it stands under. A menu of no entries is none.
    func offerContextMenu() {
        let inMenu = NodeType.menuTypes.contains(type)
        let owner = inMenu ? element.enclosing(type: .contextMenu)?.parent : element
        guard let owner, let view = owner.gtk.view else { return }

        let declared = owner.children.first { $0.type == .contextMenu }
        let menu = declared.map { GTKMenu(MenuEntry.entries(of: $0), at: .context) }
        guard let menu, !menu.isEmpty else {
            view.contextMenu = nil
            return
        }
        // A page's button's context menu a held mouse press opens too, as GNOME's buttons open a held menu.
        let held = ButtonMenu.opensContextMenuHeld(owner)
        if let shown = view.contextMenu, shown.longPressedByMouse == held {
            if !menu.stands(like: shown.menu) { shown.show(menu) }
        } else {
            view.contextMenu = GTKContextMenu(menu, on: view.widget, longPressedByMouse: held)
        }
    }

    /// Gives the button a button's menu stands on - the button this element is, or the one its menu or an entry of
    /// it stands under - the menu's entries.
    func offerButtonMenu() {
        let owner = NodeType.menuTypes.contains(type) ? element.enclosing(type: .buttonMenu)?.parent : element
        guard let owner, let button = owner.gtk.view as? GTKButtonView, button.opening != .none else { return }
        button.setMenu(GTKMenu(ButtonMenu.entries(of: owner), at: .button))
        button.showsArrow = ButtonMenu.showsArrow(owner)
    }
}
