// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One action a window's toolbar performs for the arrangement it shows.
@MainActor
struct AppKitToolbarAction {
    let identifier: NSToolbarItem.Identifier
    let title: String
    let image: NSImage?
    let isEnabled: Bool
    let perform: () -> Void
    /// A setting's state, on or off; nil for an action.
    var isOn: Bool? = nil
    /// Whether the item stands out on the bar: a setting that is on.
    var standsOut = false
    /// The menu it opens; nil for an action holding none.
    var menu: AppKitToolbarMenu? = nil
    /// Whether it is words nobody chooses (`ToolbarLabel`).
    var isLabel = false
    /// Whether its picture stands on the bar (`MountedElement.showsActionPicture`); behind the overflow, an entry of
    /// its menu, it shows its picture as every entry there.
    var showsPicture = true

    /// The picture its button on the bar shows: none where it shows its words alone.
    var barImage: NSImage? { showsPicture ? image : nil }

    /// The bar's room, `width` long where fixed: AppKit's toolbar's own flexible or fixed space.
    static func room(width: Double?) -> AppKitToolbarAction {
        var room = AppKitToolbarAction(
            identifier: width == nil ? .flexibleSpace : .space, title: "", image: nil, isEnabled: true, perform: {})
        room.roomWidth = width
        return room
    }

    /// The width of fixed room; nil for flexible room or another action.
    var roomWidth: Double?

    /// The bar's search on a strip - its field, and whether it always collapses; nil for another action.
    var search: (field: AppKitSearchFieldView, collapses: Bool)?

    /// Whether it is the bar's room, which AppKit's toolbar keeps itself.
    var isRoom: Bool { identifier == .flexibleSpace || identifier == .space }

    /// The search a strip holds among its parts, typed into `field`.
    static func search(_ field: AppKitSearchFieldView, collapses: Bool) -> AppKitToolbarAction {
        var search = AppKitToolbarAction(
            identifier: AppKitWindowToolbar.search, title: "", image: nil, isEnabled: field.takesInput, perform: {})
        search.search = (field, collapses)
        return search
    }

    /// Whether two actions draw the same toolbar item. What an action
    /// performs is taken again on every composition.
    func draws(like other: AppKitToolbarAction) -> Bool {
        identifier == other.identifier
            && title == other.title
            && image === other.image
            && isEnabled == other.isEnabled
            && isOn == other.isOn
            && standsOut == other.standsOut
            && menu?.said == other.menu?.said
            && isLabel == other.isLabel
            && showsPicture == other.showsPicture
            && roomWidth == other.roomWidth
            && search?.field === other.search?.field
            && search?.collapses == other.search?.collapses
    }
}

/// The menu a toolbar's button opens: how it opens, whether its arrow shows, its entries, and what it offers behind
/// the toolbar's overflow (`ButtonMenu`).
@MainActor
struct AppKitToolbarMenu {
    let opening: MenuOpening
    let showsArrow: Bool
    let entries: [MenuEntry]
    let inOverflow: [MenuEntry]?

    /// The submenu an action opening this menu holds behind a bar's More, titled `title`: the entries it shows there;
    /// nil where the action stands there as its own item (`ButtonMenu.inOverflow`).
    func overflowSubmenu(titled title: String) -> NSMenu? {
        guard let inOverflow else { return nil }
        let submenu = NSMenu(title: title)
        submenu.autoenablesItems = false
        for item in AppKitMenus.items(inOverflow) {
            item.menu?.removeItem(item)
            submenu.addItem(item)
        }
        return submenu
    }

    /// Everything the menu shows: a toolbar keeps its item while it says the same.
    struct Said: Equatable {
        let opening: MenuOpening
        let showsArrow: Bool
        let entries: [MenuEntry.Said]
        let inOverflow: [MenuEntry.Said]?
    }

    var said: Said {
        Said(
            opening: opening, showsArrow: showsArrow, entries: entries.map(\.said), inOverflow: inOverflow?.map(\.said))
    }
}

/// What a window's toolbar shows.
///
/// The window controller composes it from the visible arrangement, and the
/// toolbar lays it out in one order: the sidebar's part - its toggle, its
/// groups, its overflow - and the separator that tracks the sidebar, the way
/// back, the page's title where a painted band hides the system's, the
/// leading and trailing groups of actions, search, native overflow
/// and the button closing a sheet. A space stands between two groups, and
/// before the overflow, so each keeps a background of its own.
@MainActor
struct AppKitWindowChrome {
    var sidebar: NSSplitViewController?
    /// Whether the sidebar's toggle stands at the toolbar's start; the sidebar's part stays apart without it.
    var showsSidebarToggle = true
    /// The groups standing in the sidebar's part, at its start and at its end, and those behind its own overflow.
    var sidebarLeadingActions: [[AppKitToolbarAction]] = []
    var sidebarActions: [[AppKitToolbarAction]] = []
    var sidebarOverflow: [[AppKitToolbarAction]] = []

    /// How many groups of actions stand in the sidebar's part, its room counting none.
    var sidebarGroups: Int { Self.actionGroups(sidebarLeadingActions) + Self.actionGroups(sidebarActions) }

    /// How many of `groups` hold actions, room counting none.
    static func actionGroups(_ groups: [[AppKitToolbarAction]]) -> Int { groups.filter(holdsActions).count }

    /// Whether `group` holds actions, not the bar's room.
    static func holdsActions(_ group: [AppKitToolbarAction]) -> Bool { !group.allSatisfy(\.isRoom) }
    var back: AppKitToolbarAction?
    var title: NSView?
    var leadingActions: [[AppKitToolbarAction]] = []
    var actions: [[AppKitToolbarAction]] = []
    /// The groups behind the overflow, each a section of its menu.
    var overflow: [[AppKitToolbarAction]] = []
    /// The page's search, the toolbar's search item at its end.
    var search: NSView?
    /// Whether the search always stands as its magnifier until it is opened.
    var searchCollapses = false
    /// The button closing the sheet a stack's bar stands in, at the trailing edge.
    var close: AppKitToolbarAction?

    /// What the chrome's own controls say: the way back's glyph and the overflow.
    var words: ChromeWords
}

/// The one native toolbar of a StateUI window.
///
/// AppKit owns placement, overflow, the toolbar's material and window
/// dragging. A search field becomes the field of a native search item.
@MainActor
final class AppKitWindowToolbar: NSObject, NSToolbarDelegate, SearchHolding {
    static let back = NSToolbarItem.Identifier("StateUI.back")
    static let title = NSToolbarItem.Identifier("StateUI.title")
    static let search = NSToolbarItem.Identifier("StateUI.search")
    static let searchButton = NSToolbarItem.Identifier("StateUI.searchButton")
    static let overflow = NSToolbarItem.Identifier("StateUI.overflow")
    static let sidebarOverflow = NSToolbarItem.Identifier("StateUI.sidebarOverflow")
    static let close = NSToolbarItem.Identifier("StateUI.close")

    /// The system's own glyph for going back, saying `words`: one image for each.
    static func backImage(saying words: String) -> NSImage? {
        if let made = backImages[words] { return made }
        let made = NSImage(systemSymbolName: "chevron.backward", accessibilityDescription: words)
        backImages[words] = made
        return made
    }

    private static var backImages: [String: NSImage] = [:]

    let toolbar: NSToolbar

    private var identifiers: [NSToolbarItem.Identifier] = []
    private weak var sidebar: NSSplitViewController?
    private var views: [NSToolbarItem.Identifier: NSView] = [:]
    private var actions: [NSToolbarItem.Identifier: AppKitToolbarAction] = [:]
    /// What stands behind the bar's More, group by group, and behind the sidebar's part's.
    private var overflowGroups: [[AppKitToolbarAction]] = []
    private var overflowActions: [AppKitToolbarAction] { overflowGroups.flatMap { $0 } }
    private var sidebarOverflowGroups: [[AppKitToolbarAction]] = []
    private var sidebarOverflowActions: [AppKitToolbarAction] { sidebarOverflowGroups.flatMap { $0 } }

    /// The window the bar stands in, which a bar fitting itself measures in.
    weak var window: NSWindow?
    /// The menu each item opening one shows, kept so its entries stand in one menu across compositions.
    private var menus: [NSToolbarItem.Identifier: NSMenu] = [:]
    private var words: ChromeWords?

    /// How a search that always collapses stands: AppKit's search item folds as the bar narrows and never by its
    /// application's word, so a magnifier of the bar's own stands until it is opened.
    /// Design: docs/design/platforms/appkit/runtime.md#the-toolbar
    private var searchFold = BarSearchFold()

    /// The last chrome is reused when the toolbar changes width.
    private var shown: AppKitWindowChrome?

    /// How many bars were made: each is named for its place among them, no two alike.
    private static var made = 0

    /// A bar of its own name: AppKit repeats what is done to one bar on every other of the same name.
    /// Design: docs/design/platforms/appkit/runtime.md#the-toolbar
    override init() {
        Self.made += 1
        toolbar = NSToolbar(identifier: NSToolbar.Identifier("StateUI.Bar.\(Self.made)"))
        super.init()

        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
    }

    /// Shows exactly this chrome. Items that stay keep their native item and
    /// view; only what changed is written. A sheet's bar, ending with its close
    /// button, fits itself (`BarFit`): AppKit's own overflow would stand after it.
    /// The sidebar's part fits itself too: AppKit hides what it has no room for there, with no overflow of its own.
    /// Design: docs/design/platforms/appkit/runtime.md#sheets
    func apply(_ chrome: AppKitWindowChrome) {
        follow(chrome)
        shown = chrome
        guard chrome.close != nil else { return layFittingTheSidebar(chrome) }
        let standing = BarFit.standing(
            groups: AppKitWindowChrome.actionGroups(chrome.leadingActions) + AppKitWindowChrome.actionGroups(chrome.actions)
        ) { trial in
            lay(chrome, keeping: trial.groups)
            return fitsItsWindow
        }
        lay(chrome, keeping: standing.groups)
    }

    /// Follows the search of `chrome` where it always collapses: it folds again as it lets the keyboard go empty.
    private func follow(_ chrome: AppKitWindowChrome) {
        if chrome.search !== shown?.search {
            let before = shown?.search as? AppKitSearchFieldView
            before?.leaves(self)
            before?.onStandingChanged = nil
            searchFold = BarSearchFold()
            (chrome.search as? AppKitSearchFieldView)?.stands(on: self)
        }
        guard let field = chrome.search as? AppKitSearchFieldView else { return }
        field.onStandingChanged = !chrome.searchCollapses ? nil : { [weak self, weak field] _ in
            guard let self, let field, let shown else { return }
            if !field.isEdited { searchFold.letKeyboardGo(holding: field.stringValue) }
            apply(shown)
        }
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        (shown?.search as? AppKitSearchFieldView)?.onStandingChanged = nil
        shown?.search = nil
        searchFold = BarSearchFold()
    }

    /// Whether the search of `chrome` stands as its magnifier.
    private func foldsSearch(of chrome: AppKitWindowChrome) -> Bool {
        guard let field = chrome.search as? AppKitSearchFieldView else { return false }
        return searchFold.standing(
            room: 0, least: 0, holdingWords: !field.stringValue.isEmpty, isEdited: field.isEdited,
            collapses: chrome.searchCollapses) == .folded
    }

    /// The button a collapsed search stands as: it stands the toolbar's own search item in its place, opened.
    private func magnifier(of chrome: AppKitWindowChrome) -> AppKitToolbarAction {
        AppKitToolbarAction(
            identifier: Self.searchButton, title: chrome.words.search,
            image: NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: chrome.words.search),
            isEnabled: (chrome.search as? AppKitSearchFieldView)?.takesInput != false,
            perform: { [weak self] in
                guard let self, let shown else { return }
                searchFold.open()
                apply(shown)
                toolbar.items.lazy.compactMap { $0 as? NSSearchToolbarItem }.first?.beginSearchInteraction()
            })
    }

    /// Fits the bar to its window again, as the window or its sidebar resizes.
    func fitAgain() {
        guard let shown, shown.close != nil || shown.sidebarGroups > 0 else { return }
        apply(shown)
    }

    /// `chrome` with its first `count` groups in reading order on the bar, the others behind More.
    private func lay(_ chrome: AppKitWindowChrome, keeping count: Int) {
        var kept = chrome
        let leading = BarPart.fitting(chrome.leadingActions, groups: count, isGroup: AppKitWindowChrome.holdsActions)
        let ending = BarPart.fitting(
            chrome.actions, groups: max(0, count - AppKitWindowChrome.actionGroups(chrome.leadingActions)),
            isGroup: AppKitWindowChrome.holdsActions)
        (kept.leadingActions, kept.actions) = (leading.kept, ending.kept)
        lay(kept, behindMore: BarFit.groupsBehind(left: leading.left + ending.left, placed: chrome.overflow))
    }

    /// `chrome` with as many of the sidebar's part's groups on the bar as fit before the separator tracking the
    /// sidebar - the first in reading order - and the others behind the part's own More (`BarFit`).
    /// Design: docs/design/platforms/appkit/runtime.md#the-toolbar
    private func layFittingTheSidebar(_ chrome: AppKitWindowChrome) {
        guard chrome.sidebarGroups > 0 else {
            return lay(chrome, behindMore: chrome.overflow, sidebarBehind: chrome.sidebarOverflow)
        }
        let standing = BarFit.standing(groups: chrome.sidebarGroups) { trial in
            lay(chrome, keepingInTheSidebar: trial.groups)
            return sidebarFits
        }
        lay(chrome, keepingInTheSidebar: standing.groups)
    }

    /// `chrome` with the first `count` groups of the sidebar's part on the bar, the others behind its More.
    private func lay(_ chrome: AppKitWindowChrome, keepingInTheSidebar count: Int) {
        var kept = chrome
        let leading = BarPart.fitting(chrome.sidebarLeadingActions, groups: count, isGroup: AppKitWindowChrome.holdsActions)
        let ending = BarPart.fitting(
            chrome.sidebarActions, groups: max(0, count - AppKitWindowChrome.actionGroups(chrome.sidebarLeadingActions)),
            isGroup: AppKitWindowChrome.holdsActions)
        (kept.sidebarLeadingActions, kept.sidebarActions) = (leading.kept, ending.kept)
        lay(kept, behindMore: chrome.overflow,
            sidebarBehind: BarFit.groupsBehind(left: leading.left + ending.left, placed: chrome.sidebarOverflow))
    }

    /// Whether every item of the sidebar's part stands in sight; true where the bar stands in no window.
    private var sidebarFits: Bool {
        guard let window, window.toolbar === toolbar,
              let separator = identifiers.firstIndex(of: .sidebarTrackingSeparator)
        else { return true }
        window.layoutIfNeeded()
        guard let visible = toolbar.visibleItems else { return true }
        let spaces: Set<NSToolbarItem.Identifier> = [.space, .flexibleSpace]
        let shown = Set(visible.map(\.itemIdentifier))
        return identifiers[..<separator].allSatisfy { spaces.contains($0) || shown.contains($0) }
    }

    /// Whether every item of the bar stands in sight in its window, none behind AppKit's own overflow; true where it
    /// stands in no window.
    private var fitsItsWindow: Bool {
        guard let window, window.toolbar === toolbar else { return true }
        window.layoutIfNeeded()
        guard let visible = toolbar.visibleItems else { return true }
        let spaces: Set<NSToolbarItem.Identifier> = [.space, .flexibleSpace]
        let shown = Set(visible.map(\.itemIdentifier))
        return toolbar.items.allSatisfy { spaces.contains($0.itemIdentifier) || shown.contains($0.itemIdentifier) }
    }

    /// Shows `chrome`, `behindMore` behind the bar's More and `sidebarBehind` behind the sidebar's part's.
    private func lay(
        _ chrome: AppKitWindowChrome, behindMore: [[AppKitToolbarAction]], sidebarBehind: [[AppKitToolbarAction]] = []
    ) {
        let behind = behindMore.filter { !$0.isEmpty }
        let sidebarBehind = sidebarBehind.filter { !$0.isEmpty }
        var nextIdentifiers: [NSToolbarItem.Identifier] = []
        var nextViews: [NSToolbarItem.Identifier: NSView] = [:]
        var nextActions: [NSToolbarItem.Identifier: AppKitToolbarAction] = [:]

        // Two groups stand a space apart; room written between them is the bar's own, and needs none beside it.
        let place = { (groups: [[AppKitToolbarAction]]) in
            for (index, group) in groups.enumerated() {
                let isRoom = group.allSatisfy(\.isRoom)
                if index > 0, !isRoom, !groups[index - 1].allSatisfy(\.isRoom) { nextIdentifiers.append(.space) }
                for action in group {
                    nextIdentifiers.append(action.identifier)
                    if !action.isRoom { nextActions[action.identifier] = action }
                }
            }
        }
        if chrome.sidebar != nil {
            if chrome.showsSidebarToggle { nextIdentifiers.append(.toggleSidebar) }
            place(chrome.sidebarLeadingActions)
            if !chrome.sidebarActions.isEmpty || !sidebarBehind.isEmpty {
                nextIdentifiers.append(.flexibleSpace)
                place(chrome.sidebarActions)
            }
            if !sidebarBehind.isEmpty {
                if !chrome.sidebarActions.isEmpty { nextIdentifiers.append(.space) }
                nextIdentifiers.append(Self.sidebarOverflow)
            }
            nextIdentifiers.append(.sidebarTrackingSeparator)
        }
        if let back = chrome.back {
            nextIdentifiers.append(Self.back)
            nextActions[Self.back] = back
        }
        if let title = chrome.title {
            nextIdentifiers.append(Self.title)
            nextViews[Self.title] = title
        }
        place(chrome.leadingActions)
        nextIdentifiers.append(.flexibleSpace)
        place(chrome.actions)
        if !behind.isEmpty {
            if !chrome.actions.isEmpty { nextIdentifiers.append(.space) }
            nextIdentifiers.append(Self.overflow)
        }
        if let search = chrome.search {
            if foldsSearch(of: chrome) {
                nextIdentifiers.append(Self.searchButton)
                nextActions[Self.searchButton] = magnifier(of: chrome)
            } else {
                nextIdentifiers.append(Self.search)
                nextViews[Self.search] = search
            }
        }
        if let close = chrome.close {
            nextIdentifiers.append(Self.close)
            nextActions[Self.close] = close
        }

        // An item opening a menu is another kind of toolbar item.
        let sameItems = nextIdentifiers == identifiers
            && nextActions.allSatisfy { (actions[$0.key]?.menu == nil) == ($0.value.menu == nil) }
            && chrome.sidebar === sidebar
            && nextViews.count == views.count
            && nextViews.allSatisfy { views[$0.key] === $0.value }
        let drawsAlike = nextActions.allSatisfy { identifier, action in
            actions[identifier].map { $0.draws(like: action) } ?? false
        }
            && behind.map(\.count) == overflowGroups.map(\.count)
            && zip(behind.flatMap { $0 }, overflowActions).allSatisfy { $0.draws(like: $1) }
            && sidebarBehind.map(\.count) == sidebarOverflowGroups.map(\.count)
            && zip(sidebarBehind.flatMap { $0 }, sidebarOverflowActions).allSatisfy { $0.draws(like: $1) }
            && chrome.words == words

        // An item standing for another kind of item, another view or another sidebar now is made again.
        let isMadeAgain = { [actions, views, sidebar] (identifier: NSToolbarItem.Identifier) in
            [.toggleSidebar, .sidebarTrackingSeparator].contains(identifier) && chrome.sidebar !== sidebar
                || (actions[identifier]?.menu == nil) != (nextActions[identifier]?.menu == nil)
                || views[identifier] !== nextViews[identifier]
        }
        identifiers = nextIdentifiers
        menus = menus.filter { nextActions[$0.key]?.menu != nil }
        sidebar = chrome.sidebar
        views = nextViews
        actions = nextActions
        overflowGroups = behind
        sidebarOverflowGroups = sidebarBehind
        words = chrome.words

        if sameItems {
            if !drawsAlike { toolbar.items.forEach(configure) }
            return
        }

        // The others stay in their window: a search made again would lose the keyboard with it.
        for index in toolbar.items.indices.reversed() where isMadeAgain(toolbar.items[index].itemIdentifier) {
            toolbar.removeItem(at: index)
        }
        for change in nextIdentifiers.difference(from: toolbar.items.map(\.itemIdentifier)) {
            switch change {
            case .remove(let index, _, _): toolbar.removeItem(at: index)
            case .insert(let index, let identifier, _): toolbar.insertItem(withItemIdentifier: identifier, at: index)
            }
        }
        toolbar.items.forEach(configure)
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        identifiers
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        identifiers + [.flexibleSpace, .space, .toggleSidebar, .sidebarTrackingSeparator]
    }

    /// The system's sidebar toggle toggles this window's sidebar view, whoever
    /// holds the keyboard focus.
    func toolbarWillAddItem(_ notification: Notification) {
        guard let item = notification.userInfo?["item"] as? NSToolbarItem,
              item.itemIdentifier == .toggleSidebar
        else { return }

        item.target = sidebar
        item.action = #selector(NSSplitViewController.toggleSidebar(_:))
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        if itemIdentifier == .sidebarTrackingSeparator, let sidebar {
            return NSTrackingSeparatorToolbarItem(
                identifier: itemIdentifier,
                splitView: sidebar.splitView,
                dividerIndex: 0)
        }

        // A search field stands as the toolbar's own search item, which draws it as AppKit's rounded field: a
        // field the toolbar holds as a plain item's view stands there with no field drawn at all.
        // Design: docs/design/platforms/appkit/runtime.md#the-toolbar
        let item: NSToolbarItem = if [Self.overflow, Self.sidebarOverflow].contains(itemIdentifier)
            || actions[itemIdentifier]?.menu != nil {
            NSMenuToolbarItem(itemIdentifier: itemIdentifier)
        } else if views[itemIdentifier] is NSSearchField {
            NSSearchToolbarItem(itemIdentifier: itemIdentifier)
        } else {
            NSToolbarItem(itemIdentifier: itemIdentifier)
        }
        // The ways out stay in sight on a crowded bar: the actions give way first.
        if itemIdentifier == Self.back || itemIdentifier == Self.close { item.visibilityPriority = .high }
        configure(item)
        return item
    }

    private func configure(_ item: NSToolbarItem) {
        let identifier = item.itemIdentifier

        if let view = views[identifier] {
            if let search = item as? NSSearchToolbarItem, let field = view as? NSSearchField {
                if search.searchField !== field {
                    // AppKit's search item enables the field it is given: whether it takes input is its element's.
                    search.searchField = field
                    if let ours = field as? AppKitSearchFieldView { ours.isEnabled = ours.takesInput }
                }
            } else {
                item.view = view
            }
            return
        }

        if [Self.overflow, Self.sidebarOverflow].contains(identifier), let menuItem = item as? NSMenuToolbarItem {
            menuItem.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: words?.more)
            menuItem.label = words?.more ?? ""
            menuItem.showsIndicator = false
            menuItem.menu = identifier == Self.overflow
                ? overflowMenu(overflowGroups) : overflowMenu(sidebarOverflowGroups)
            return
        }

        guard let action = actions[identifier] else { return }
        if action.isLabel {
            item.label = action.title
            item.paletteLabel = action.title
            item.view = AppKitBarLabel(action.title, image: action.image)
            item.isBordered = false
            return
        }
        item.label = action.title
        item.paletteLabel = action.title
        item.toolTip = action.title
        item.image = action.barImage
        item.title = action.barImage == nil ? action.title : ""
        item.isBordered = true
        item.isNavigational = identifier == Self.back
        item.target = self
        item.action = #selector(performAction(_:))
        item.autovalidates = false
        item.isEnabled = action.isEnabled
        item.style = action.standsOut ? .prominent : .plain
        if let menu = action.menu, let menuItem = item as? NSMenuToolbarItem { show(menu, on: menuItem) }
        // A setting's state as AppKit holds it on an item: the menu item it shows as words alone or in the overflow.
        item.menuFormRepresentation = action.isOn.map { isOn in
            let form = NSMenuItem(title: action.title, action: #selector(performForm(_:)), keyEquivalent: "")
            form.target = self
            form.representedObject = identifier
            form.image = action.image
            form.state = isOn ? .on : .off
            form.isEnabled = action.isEnabled
            return form
        }
    }

    /// An item opening `menu`: its click opens it where the button has none of its own - an arrow saying so as the
    /// tree says - else AppKit's arrow beside the button opens it, or, with no arrow, the button held.
    /// Design: docs/design/platforms/appkit/runtime.md#the-toolbar
    private func show(_ menu: AppKitToolbarMenu, on item: NSMenuToolbarItem) {
        let shown = menus[item.itemIdentifier] ?? NSMenu()
        menus[item.itemIdentifier] = shown
        Self.fill(shown, with: AppKitMenus.items(menu.entries))
        item.menu = shown
        switch menu.opening {
        case .click:
            item.target = nil
            item.action = nil
            item.showsIndicator = menu.showsArrow
        case .arrow, .none: item.showsIndicator = true
        case .longPress: item.showsIndicator = false
        }
    }

    /// `menu` holding `items` alone, each taken out of the menu it stood in before.
    private static func fill(_ menu: NSMenu, with items: [NSMenuItem]) {
        menu.autoenablesItems = false
        menu.removeAllItems()
        for item in items {
            item.menu?.removeItem(item)
            menu.addItem(item)
        }
    }

    /// An overflow's menu of `groups`: each action an item holding its identifier - a menu open as the bar changes still
    /// runs what it shows - an action opening a menu a submenu under its words.
    private func overflowMenu(_ groups: [[AppKitToolbarAction]]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        // A line between two groups: before the first action of each group after the first.
        var firsts: Set<Int> = []
        var count = 0
        for group in groups.dropLast() {
            count += group.count
            firsts.insert(count)
        }
        for (index, action) in groups.flatMap({ $0 }).enumerated() {
            if firsts.contains(index) { menu.addItem(.separator()) }
            let item = NSMenuItem(
                title: action.title,
                action: #selector(performOverflow(_:)),
                keyEquivalent: "")
            item.target = self
            item.representedObject = action.identifier
            item.image = action.image
            item.isEnabled = action.isEnabled && !action.isLabel
            item.state = action.isOn == true ? .on : .off
            if let submenu = action.menu?.overflowSubmenu(titled: action.title) {
                item.target = nil
                item.action = nil
                item.submenu = submenu
            }
            menu.addItem(item)
        }
        return menu
    }

    @objc private func performAction(_ sender: NSToolbarItem) {
        actions[sender.itemIdentifier]?.perform()
    }

    @objc private func performForm(_ sender: NSMenuItem) {
        (sender.representedObject as? NSToolbarItem.Identifier).flatMap { actions[$0] }?.perform()
    }

    @objc private func performOverflow(_ sender: NSMenuItem) {
        guard let chosen = sender.representedObject as? NSToolbarItem.Identifier else { return }
        (actions[chosen] ?? (sidebarOverflowActions + overflowActions).first { $0.identifier == chosen })?.perform()
    }

    var identifiersForTesting: [NSToolbarItem.Identifier] { identifiers }
    var sidebarForTesting: NSSplitViewController? { sidebar }

    var actionTitlesForTesting: [String] {
        identifiers.compactMap { $0 == Self.back || $0 == Self.close ? nil : actions[$0]?.title }
    }

    var overflowTitlesForTesting: [String] { overflowActions.map(\.title) }

    /// The actions behind the overflow, each by its identifier and whether it can be chosen.
    var overflowForTesting: [(identifier: NSToolbarItem.Identifier, isEnabled: Bool)] {
        overflowActions.map { ($0.identifier, $0.isEnabled && !$0.isLabel) }
    }

    /// The actions behind the sidebar's part's overflow, each by its identifier and whether it can be chosen.
    var sidebarOverflowForTesting: [(identifier: NSToolbarItem.Identifier, isEnabled: Bool)] {
        sidebarOverflowActions.map { ($0.identifier, $0.isEnabled && !$0.isLabel) }
    }

    func itemForTesting(_ identifier: NSToolbarItem.Identifier) -> NSToolbarItem? {
        toolbar.items.first { $0.itemIdentifier == identifier }
    }

    /// The overflow's menu item standing for the action `identifier`; nil where no overflow lists it.
    func overflowItemForTesting(_ identifier: NSToolbarItem.Identifier) -> NSMenuItem? {
        let menus = [Self.overflow, Self.sidebarOverflow].compactMap { (itemForTesting($0) as? NSMenuToolbarItem)?.menu }
        return menus.lazy.flatMap(\.items).first { $0.representedObject as? NSToolbarItem.Identifier == identifier }
    }

    func itemForTesting(titled title: String) -> NSToolbarItem? {
        toolbar.items.first { $0.label == title && views[$0.itemIdentifier] == nil }
    }

    /// Chooses the action `identifier` as the user does - on the bar, or its item in the overflow, where one opening a
    /// submenu runs nothing - where it can be chosen.
    func performForTesting(_ identifier: NSToolbarItem.Identifier) {
        if actions[identifier] == nil, let item = overflowItemForTesting(identifier) {
            guard item.isEnabled, item.submenu == nil, let menu = item.menu else { return }
            return menu.performActionForItem(at: menu.index(of: item))
        }
        guard let action = actions[identifier], action.isEnabled, !action.isLabel else { return }
        action.perform()
    }
}

/// The application's title area: its mark and name,
/// standing at the trailing edge of the window's title bar in the system's
/// colors, or in the bar's foreground over a painted band.
@MainActor
final class AppKitTitleAreaView: NSStackView {
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        orientation = .horizontal
        alignment = .centerY
        spacing = 6
        edgeInsets = NSEdgeInsets(top: 0, left: 8, bottom: 0, right: 14)

        iconView.imageScaling = .scaleProportionallyDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
        ])

        titleLabel.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail

        addArrangedSubview(iconView)
        addArrangedSubview(titleLabel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitTitleAreaView is created in code")
    }

    func apply(title: String, image: NSImage?, foreground: NSColor?) {
        titleLabel.textColor = foreground ?? .labelColor
        titleLabel.stringValue = title
        titleLabel.isHidden = title.isEmpty
        iconView.image = image
        iconView.isHidden = image == nil
    }

    var titleForTesting: String { titleLabel.stringValue }
    var titleColorForTesting: NSColor? { titleLabel.textColor }
    var imageForTesting: NSImage? { iconView.image }
}
#endif
