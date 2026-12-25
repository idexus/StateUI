// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view's context menu on the Web: the menu its element declares, as its entries stand when the user asks for it.
/// Design: docs/design/platforms/web/pages.md#menus
extension WebElement {
    /// Listens on the view for the user's asking for its menu - a right click, a finger held still - once its element
    /// declares a context menu; a menu of no entries shows nothing.
    func offerContextMenu() {
        guard let view else { return }
        // A split or a held button hears the asking itself and hands it on (offerButtonMenu): one listener a node.
        guard !WebButtonMenu.hearsAskingForMenu(ButtonMenu.opening(of: element)) else { return }
        let offers = element.children.contains { $0.type == .contextMenu }
        // The listener stays; the mark says whether the view offers a menu now, and one that offers none has the browser's.
        if listensForMenu { return view.attribute("data-holds-menu", offers ? "" : nil) }
        guard offers else { return }
        listensForMenu = true
        view.listenForMenu { [weak self] in self?.showContextMenu() }
    }

    /// Shows the view's context menu, its entries as they stand now, at the pointer - every one disabled where the
    /// view is.
    private func showContextMenu() {
        guard let declared = element.children.first(where: { $0.type == .contextMenu }) else { return }
        let menu = WebMenu(MenuEntry.entries(of: declared))
        menuShown = menu
        menu.show(at: WebRelay.eventPointer.at, of: element)
    }

    /// Makes a button holding a menu open it, its entries as they stand then, under the button, as the button
    /// opens it: its click, an arrow of its own, or as the user asks for a menu - which its context menu takes where
    /// it holds one. How a button opens its menu is its own for good; whether its arrow shows follows the tree.
    func offerButtonMenu() {
        guard let button = view as? WebButtonView else { return }
        let opening = ButtonMenu.opening(of: element)
        guard opening != .none else { return }
        button.showsMenuArrow(ButtonMenu.showsArrow(element) || opening == .arrow)
        guard !listensForButtonMenu else { return }
        listensForButtonMenu = true
        let open = { [weak self, weak button] in
            guard let self, let button else { return }
            let menu = WebMenu(ButtonMenu.entries(of: element))
            menuShown = menu
            menu.show(under: button, of: element)
        }
        // Asked for a menu, the button's context menu where it takes the asking, else its own.
        button.holdMenu(opening, open: open) { [weak self] in
            guard let self else { return }
            if ButtonMenu.opensContextMenuHeld(element) { showContextMenu() } else { open() }
        }
    }
}
