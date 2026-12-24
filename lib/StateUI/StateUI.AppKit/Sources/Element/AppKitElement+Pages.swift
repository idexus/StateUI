// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements on AppKit: a tabbed view's tabs and a sidebar view's sidebar kept with the tree, the
/// user's choices on them handed to the host layer, which tells the pages and the states, and menus built from the
/// host layer's walk.
/// Design: docs/design/host/pages.md
extension AppKitElement {
    /// The tab the user selected on a tabbed view, which the host layer shows.
    var selectedTabIndex: Int? {
        (view as? AppKitTabView)?.selection.selected
    }

    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (view as? AppKitSidebarView)?.isEffectivelyPresented
    }

    /// The sheet's toolbar shows the visible page's, and stands where a stack brings it.
    func showsInASheetTheTopItems(of page: MountedElement) -> Bool { element.bringsABar && element.visiblePage === page }

    /// The window's arrangement of pages among its children.
    var pageNode: AppKitElement? {
        element.arrangedChildren.first { NodeType.pageTypes.contains($0.type) }?.appKit
    }

    var pageView: NSView? {
        pageNode?.presentableViews.first
    }

    var presentablePageView: NSView? { presentableViews.first }

    /// The tabs of a tabbed view: its pages, each under its title and its picture, the tab the tree asks for, and
    /// whether they stand in the window's row.
    func arrangeTabs(_ tabs: AppKitTabView) {
        tabs.tabsShownByWindow = element.tabsStandInWindow
        tabs.onSelection = { [weak self] previous, selected in self?.tabSelected(from: previous, to: selected) }
        let shownInstead = tabs.setItems(
            zip(element.arrangedChildren.map(\.appKit), element.shownTabs).compactMap { child, tab in
                child.layoutItem.map {
                    AppKitTab(id: child.element.id, layout: $0, tab: tab, image: tab.picture.flatMap { host?.image($0) })
                }
            },
            requestedIndex: element.whole(.selectedTab))
        if let shownInstead { host?.runtime.tabShownInstead(element, shownInstead) }
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func tabSelected(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    /// The sidebar showed or hid on screen: the host layer tells its page and the state.
    func sidebarShown(_ presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
    }

    /// Attaches the view's context menu slot to AppKit. The slot stays a child for identity and sparse updates, but
    /// never becomes a visual child in the native layout.
    func configureContextMenu() {
        guard let view else { return }
        // A button's own menu stands apart (configureButtonMenu); its context menu a held press opens too.
        (view as? AppKitButtonView)?.opensContextMenuHeld = { [weak self] in
            self.map { ButtonMenu.opensContextMenuHeld($0.element) } ?? false
        }
        let items = slot(.contextMenu).map { AppKitMenus.items(MenuEntry.entries(of: $0.element)) } ?? []
        guard !items.isEmpty else {
            view.menu = nil
            return
        }

        let menu = view.menu ?? NSMenu()
        menu.autoenablesItems = false
        menu.removeAllItems()
        for item in items { menu.addItem(item) }
        view.menu = menu
    }
}

extension AppKitElement {
    /// Gives a button holding a menu its menu's entries, AppKit's items standing on their elements.
    func configureButtonMenu() {
        guard let button = view as? AppKitButtonView, button.opening != .none else { return }
        button.offer(AppKitMenus.items(ButtonMenu.entries(of: element)))
    }
}

/// AppKit's menus, built from the host layer's walk: a native item for each entry, kept on its element so the same
/// item stands across walks, each item telling its element when chosen; a picker's group its rows, standing among
/// the entries, the selected one's `state` on; a heading a section header.
@MainActor
enum AppKitMenus {
    /// The native items for `entries`, in order.
    static func items(_ entries: [MenuEntry]) -> [NSMenuItem] {
        entries.flatMap { entry -> [NSMenuItem] in
            switch entry.kind {
            case .separator: [.separator()]
            case .item: [item(entry, submenu: nil)]
            case .submenu: [item(entry, submenu: items(entry.entries))]
            case .choices: items(entry.entries)
            case .option(let option): [row(entry, option)]
            case .heading: [heading(entry)]
            }
        }
    }

    /// The identifier a menu on the bar is known by as the platform's `standard` one.
    nonisolated static func identifier(_ standard: StandardMenu) -> NSUserInterfaceItemIdentifier {
        NSUserInterfaceItemIdentifier(standard.description)
    }

    /// Where a menu the bar holds none of its identity stands: a standard one where the platform puts it - View after
    /// Edit, Help last - and any other before Window.
    static func place(of standard: StandardMenu?, in main: NSMenu) -> Int {
        let index = { (standard: StandardMenu) in main.items.firstIndex { $0.identifier == identifier(standard) } }
        switch standard {
        case .help: return main.items.count
        case .view: return index(.edit).map { $0 + 1 } ?? index(.window) ?? main.items.count
        default: return index(.window) ?? main.items.count
        }
    }

    /// A heading: the Mac's section header, in the heading's words, kept on its element.
    private static func heading(_ entry: MenuEntry) -> NSMenuItem {
        let item = NSMenuItem.sectionHeader(title: entry.title)
        entry.element?.appKit.platformMenuItem = item
        return item
    }

    /// A row of a picker's group: an item of its own for each option's value.
    private static func row(_ entry: MenuEntry, _ option: MenuOption) -> NSMenuItem {
        guard let element = entry.element?.appKit else { return .separator() }

        let item = element.optionItem(option)
        item.title = entry.title
        item.image = entry.icon.flatMap { element.host?.image($0) }?.glyph(tinted: false)
        item.isEnabled = entry.isEnabled
        item.state = entry.isOn == true ? .on : .off
        item.representedObject = option
        item.target = element
        item.action = #selector(AppKitElement.optionChosen(_:))
        return item
    }

    private static func item(_ entry: MenuEntry, submenu entries: [NSMenuItem]?) -> NSMenuItem {
        guard let element = entry.element?.appKit else { return .separator() }

        let item = element.platformMenuItem ?? NSMenuItem()
        element.platformMenuItem = item
        item.title = entry.title
        item.isEnabled = entry.isEnabled
        item.setAccessibilityIdentifier(entry.identifier)
        item.image = entry.icon.flatMap { element.host?.image($0) }?.glyph(tinted: false)
        item.attributedTitle = NSAttributedString(
            string: entry.title, attributes: entry.isDestructive ? [.foregroundColor: NSColor.systemRed] : [:])

        item.state = entry.isOn == true ? .on : .off
        let spelled = entry.keyboardShortcut.map(AppKitShortcuts.equivalent(of:)) ?? (key: "", modifiers: [])
        item.keyEquivalent = spelled.key
        item.keyEquivalentModifierMask = spelled.modifiers
        if let entries {
            item.target = nil
            item.action = nil
            let menu = item.submenu ?? NSMenu(title: entry.title)
            menu.title = entry.title
            menu.autoenablesItems = false
            menu.removeAllItems()
            for child in entries { menu.addItem(child) }
            item.submenu = menu
        } else {
            item.target = element
            item.action = #selector(AppKitElement.clicked(_:))
            item.submenu = nil
        }
        return item
    }
}
#endif
