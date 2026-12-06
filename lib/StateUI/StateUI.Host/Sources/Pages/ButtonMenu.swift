// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A button's menu (`.menu` on a `Button` or a `ToolbarButton`), read alike on every host: how it opens, from the
/// patch the button is made from or as it stands, whether its arrow shows, the entries its menu holds, and what a
/// bar's button holding one offers behind the bar's overflow.
/// Design: docs/design/views/controls.md#a-buttons-menu
@_spi(Host) @MainActor public enum ButtonMenu {
    /// How a button made from `patch` opens its menu: its menu among its children, and the opening it says.
    public static func opening(made patch: HostPatch?) -> ResolvedButtonMenuOpening {
        guard let patch, patch.type == .button else { return .none }
        let holdsMenu = if case .arranged(let children) = patch.children {
            children.contains { $0.type == .buttonMenu }
        } else {
            false
        }
        return ResolvedButtonMenuOpening(holdsMenu: holdsMenu, written: patch.properties[.menuOpening])
    }

    /// How `button` - a button or a bar's button - opens its menu as it stands.
    public static func opening(of button: MountedElement) -> ResolvedButtonMenuOpening {
        guard button.type == .button || button.type == .toolbarButton else { return .none }
        return ResolvedButtonMenuOpening(holdsMenu: menu(of: button) != nil, written: button.value(.menuOpening))
    }

    /// Whether a button made from `patch`, opening its menu by its click, shows the arrow saying so: unless the patch
    /// says it shows none.
    public static func showsArrow(made patch: HostPatch?) -> Bool {
        opening(made: patch) == .click && patch?.properties[.showsMenuArrow]?.bool != false
    }

    /// Whether a button opening its menu by its click shows the arrow saying so: unless the tree says it shows none.
    public static func showsArrow(_ button: MountedElement) -> Bool {
        opening(of: button) == .click && button.value(.showsMenuArrow)?.bool != false
    }

    /// The words a screen reader meets a split button's arrow by - its own road to the split's menu, a menu button
    /// beside the button or an action of the button's, as a reader reaches no part of a press - the platform's word
    /// for more; nil for a button opening its menu any other way, or holding none.
    /// Design: docs/design/views/controls.md#a-buttons-menu
    public static func arrowWords(for opening: ResolvedButtonMenuOpening) -> String? {
        opening == .arrow ? CoreLink().chromeWords.more : nil
    }

    /// Whether a held press opens `element`'s context menu, as the other mouse button does: a page's button holding
    /// one whose click is its own - plain or split - which a host whose buttons open a held menu (AppKit, GTK) opens
    /// on a held mouse press too.
    /// Design: docs/design/views/controls.md#a-buttons-menu
    public static func opensContextMenuHeld(_ element: MountedElement) -> Bool {
        guard element.type == .button, opening(of: element) != .click,
              let slot = element.children.first(where: { $0.type == .contextMenu })
        else { return false }
        return !MenuEntry.entries(of: slot).isEmpty
    }

    /// The entries `button`'s menu holds, in order; none for a button holding no menu.
    public static func entries(of button: MountedElement) -> [MenuEntry] {
        menu(of: button).map(MenuEntry.entries(of:)) ?? []
    }

    /// The menu `button` holds, where it holds one.
    public static func menu(of button: MountedElement) -> MountedElement? {
        button.children.first { $0.type == .buttonMenu }
    }

    /// What a bar's button holding a menu offers behind the bar's overflow, as a submenu under its words: its own
    /// action first where its click is its own, a line, then its menu's entries; nil where it stands there as its own
    /// item - a button holding no menu, or a menu holding nothing.
    /// Design: docs/design/host/pages.md#a-bar-buttons-menu
    public static func inOverflow(_ button: MountedElement) -> [MenuEntry]? {
        let entries = entries(of: button)
        guard !entries.isEmpty else { return nil }
        guard opening(of: button) != .click else { return entries }
        return [MenuEntry.entry(of: button), .separator] + entries
    }

    /// A bar's item as its overflow lists it: an item, or - a button holding a menu - a submenu under its words
    /// holding what it offers there (`inOverflow`).
    public static func overflowEntry(of item: MountedElement) -> MenuEntry {
        inOverflow(item).map { MenuEntry(menu: item, entries: $0) } ?? MenuEntry.entry(of: item)
    }
}
