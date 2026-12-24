// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements: a stack's bar, a tabbed view's row and a sidebar view's drawer kept with the tree, and
/// the user's choices on them handed to the host layer, which tells the pages and the states.
/// Design: docs/design/platforms/android/pages.md
extension AndroidElement {
    /// The tab the user selected on a tabbed view, which the host layer shows.
    var selectedTabIndex: Int? {
        (view as? AndroidTabView)?.selection.selected
    }

    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (view as? AndroidSidebarView)?.isPresented
    }

    /// Keeps an arrangement's own parts with the tree: a stack's bar, a tabbed view's row, a sidebar view's sidebar.
    func arrangePages(changed: Set<PropertyKey>) {
        switch type {
        case .navigationStack:
            refreshBar()
        case .tabView:
            refreshTabs()
        case .sidebarView:
            guard let split = view as? AndroidSidebarView else { return }
            if let host { split.slide(on: host.runtime.sidebarSlides, mount: element.mount) }
            split.layouts = host?.runtime.travelingLayouts
            let mounted = element
            split.detailElement = { [weak mounted] in mounted?.arrangedChildren.dropFirst().first }
            split.onScrimTapped = { [weak self] in self?.changeSidebarVisibility(to: false) }
            split.onAdapted = { [weak self] in
                self?.sidebarShown(true)
                self?.refreshBars()
            }
            split.onPlaced = { [weak self] in self?.refreshBars() }
            if changed.contains(.showsSidebar) { split.present(value(.showsSidebar)?.bool == true) }
            groundSidebar()
            // The sidebar's bar, and the detail's bars showing the sidebar's toggle where it does not show beside
            // them: they are told once the split holds both its pages.
            refreshBars()
        default:
            break
        }
        // What an arrangement declares of the bar reaches every bar under it.
        // Design: docs/design/platforms/android/pages.md#the-bar
        if type != .page, NodeType.pageTypes.contains(type), !changed.isDisjoint(with: Self.barValues) { refreshBars() }
    }

    /// Stands a sidebar view's sidebar on its materials - Android blurs nothing behind a view, so a blur stands as its
    /// color.
    func groundSidebar() {
        guard let split = view as? AndroidSidebarView else { return }
        let color = { (over: Bool) in
            self.element.sidebarMaterial(over: over).painted.flatMap { HostBrush($0).firstColor }.flatMap(AndroidView.argb)
        }
        split.grounds = (color(false), color(true))
    }

    /// What an arrangement declares of the bars under it.
    static let barValues: Set<PropertyKey> = [.barBackground, .barForegroundColor]

    /// Shows on a tabbed view's row its tabs' titles and pictures, and the tab the tree selects.
    private func refreshTabs() {
        guard let tabs = view as? AndroidTabView else { return }

        var row = AndroidTabView.Row()
        row.tabs = element.shownTabs
        let colors = element.barColors
        row.background = colors.background
        // Words on a written color: white on a dark one, the text's own on a light one (`BandTextColor`); the selected
        // tab's in the color written for them.
        if let background = row.background, BandTextColor.light(on: background) == true {
            row.selectedColor = .color(red: 255, green: 255, blue: 255, alpha: 255)
            row.color = .color(red: 255, green: 255, blue: 255, alpha: 170)
        }
        if let written = colors.foreground { row.selectedColor = written }
        if let shownInstead = tabs.show(row, requested: element.whole(.selectedTab), among: element.arrangedChildren.map(\.id)) {
            host?.runtime.tabShownInstead(element, shownInstead)
        }
        tabs.onSelection = { [weak self] previous, selected in self?.selectTab(from: previous, to: selected) }
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func selectTab(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    // MARK: - The way back

    /// The way back a sidebar offers before any other: where it slides over the page and shows, it closes.
    var drawerBack: (() -> Void)? {
        switch type {
        case .sidebarView:
            if let split = view as? AndroidSidebarView, split.overlays, split.isPresented {
                return { [weak self] in self?.changeSidebarVisibility(to: false) }
            }
            return arranged.dropFirst().first?.drawerBack
        case .navigationStack: return arranged.last?.drawerBack
        case .tabView: return element.selectedTab?.android.drawerBack
        default: return nil
        }
    }

    /// The user showed or hid a sidebar view's sidebar: it shows as they said, and the host layer tells its page and
    /// the state.
    func changeSidebarVisibility(to presented: Bool) {
        guard type == .sidebarView, let split = view as? AndroidSidebarView, split.isPresented != presented else { return }

        split.present(presented)
        sidebarShown(presented)
        refreshBars()
    }

    /// The sidebar showed or hid: the host layer tells its page and the state.
    private func sidebarShown(_ presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
        host?.refreshBack()
    }

    // MARK: - A stack's bar

    /// Shows on a stack's bar what its visible page says: the title - the page's the host layer names it by
    /// (`titledPage`), or the view standing in for it - and the colors its path declares, the way
    /// back or to the sidebar, the page's actions in their order, and the menus its path declares behind the overflow.
    /// Design: docs/design/platforms/android/pages.md#the-bar
    func refreshBar() {
        if type == .sidebarView {
            refreshSidebarBar()
            return refreshDetailBar()
        }
        guard type == .navigationStack, let navigation = view as? AndroidNavigationStackView else { return }
        let page = element.visiblePage
        let colors = page?.barColors ?? element.barColors
        navigation.setShowsBar(element.arrangedChildren.last?.showsTheStacksBar ?? true)
        AndroidRuntime.shared?.showStatusWords()
        let bar = navigation.bar(taking: AndroidBarView.Words(on: colors.background))
        showBar(bar, page: page)
    }

    /// A page that stands alone, in its window or a tab, has a top toolbar of its own while it has actions to show.
    /// Design: docs/design/host/pages.md#a-page-that-stands-alone
    func refreshItsOwnBar() {
        guard let page = view as? AndroidPageView else { return }
        let words = element.showsItsOwnBar ? AndroidBarView.Words(on: element.barColors.background) : nil
        if let bar = page.actionBar(taking: words) { showBar(bar, page: element) }
    }

    private func showBar(_ bar: AndroidBarView, page: MountedElement?) {
        let colors = page?.barColors ?? element.barColors

        var content = AndroidBarView.Content()
        // A page showing no title leaves the bar's place for it empty; the window keeps its name.
        let titled = element.titledPage
        content.title = titled?.value(.showsTitle)?.bool == false ? nil : titled?.value(PageElementContract.title.token)?.string ?? ""
        content.background = colors.background
        content.foreground = BandTextColor.color(on: colors.background, written: colors.foreground)
        let items = Self.fill(&content, with: page?.chromeActions ?? ChromeActions(), menus: page?.chromeMenus.menus ?? [])
        // The sidebar's toggle first while the sidebar does not stand beside the detail shown, then the way back -
        // where the sidebar view offers the toggle.
        // Design: docs/design/platforms/android/pages.md#the-bar
        let way: AndroidBarView.Navigation =
            element.stackItsBarPops != nil ? .back : element.offersClose ? .close : .none
        if let split = enclosingSplit, !split.sidebarStandsBeside,
           split.element.offersSidebarToggle {
            content.navigation = .sidebar
            content.afterNavigation = way
        } else {
            content.navigation = way
        }

        bar.show(content)
        bar.showSearch(page?.chromeActions.search?.android.layoutItem?.view)
        Self.offer(items, on: bar)
        bar.onNavigation = { [weak self] in self?.pressed(content.navigation) }
        bar.onAfterNavigation = { [weak self] in self?.pressed(content.afterNavigation) }
    }

    /// Writes on `content` the actions a bar shows - its groups in reading order, as Android's bar has no place at
    /// the leading edge beside the navigation button, then those behind its overflow, each group a group of
    /// Android's menu - and `menus` behind the overflow: the items, each at its place.
    /// Design: docs/design/platforms/android/pages.md#the-bar
    private static func fill(
        _ content: inout AndroidBarView.Content, with actions: ChromeActions, menus: [MenuEntry]
    ) -> [AndroidMenus.Choice] {
        // A line parts two groups of the bar's menu, which stand apart anyway; the bar keeps no room among them.
        let standing = BarPart.groups(of: actions.start + actions.end, leavingRoomOn: "Android's toolbar")
        let onBar = standing.flatMap { $0 }
        let groups = standing + actions.overflowSections
        let shown = groups.flatMap { $0 }
        // Each item's place - its menu item's id less one - in the order the bar's menu is written: an action, the
        // entries of a menu it opens there, and then the menus behind the overflow.
        var items: [AndroidMenus.Choice] = []
        var splits: [MountedElement] = []
        content.actions = shown.map { item in
            item.android.menuPlace = items.count
            items.append(AndroidMenus.Choice(element: item))
            var action = item.android.menuItem
            action.onBar = onBar.contains { $0 === item }
            action.withText = action.onBar && item.showsActionWords
            // Its words alone on the bar: no picture beside them (`TextAndIconArithmetic`).
            if action.onBar, !item.showsActionPicture { action.picture = nil }
            action.group = groups.firstIndex { $0.contains { $0 === item } } ?? groups.count
            // Words nobody chooses: a label on the bar, drawn whole; behind its overflow an entry drawn dimmed. The
            // menu makes a label no choice wherever Android stands it (`StateUIMenus`).
            if item.type == .toolbarLabel { (action.isLabel, action.isEnabled) = (true, action.onBar) }
            // A bar's button holding a menu: on the bar, its menu where its click opens it, else its action there and
            // its menu behind the overflow; behind the overflow, a submenu of what it offers there.
            // Design: docs/design/platforms/android/pages.md#the-bar
            switch ButtonMenu.opening(of: item) {
            case .none: break
            case .click where action.onBar: action.entries = Self.menuEntries(ButtonMenu.entries(of: item), items: &items)
            // Behind the overflow, a submenu of what it offers there - none where it offers nothing: its own action.
            case _ where !action.onBar:
                action.entries = ButtonMenu.inOverflow(item).map { Self.menuEntries($0, items: &items) }
            default: splits.append(item)
            }
            return action
        }
        let splitMenus = splits.map { item in
            AndroidMenus.Entry.menu(
                item.value(.text)?.string ?? "", isEnabled: item.isEffectivelyEnabled,
                Self.menuEntries(ButtonMenu.entries(of: item), items: &items))
        }
        content.menus = splitMenus + Self.menuEntries(menus, items: &items)
        content.targets = items.map(\.target)
        return items
    }

    /// Lets the user choose `items` on `bar`, each by the number the bar gave it.
    private static func offer(_ items: [AndroidMenus.Choice], on bar: AndroidBarView) {
        bar.items = items.map(\.element)
        let offered = Dictionary(items.map { ($0.target, $0) }) { first, _ in first }
        bar.onBarChose = { [weak bar] number in bar?.target(numbered: number).flatMap { offered[$0] }?.choose() }
    }

    /// The user pressed a stack's bar's button doing `what`: going back, closing the sheet, or showing the sidebar.
    private func pressed(_ what: AndroidBarView.Navigation) {
        switch what {
        case .back: if let stack = element.stackItsBarPops { host?.goBack(.pop(stack)) }
        case .close: if let way = element.closingItsSheet { host?.goBack(way) }
        case .sidebar:
            guard let split = enclosingSplit else { return }
            split.changeSidebarVisibility(to: (split.view as? AndroidSidebarView)?.isPresented != true)
        case .none: break
        }
    }

    /// Shows on a sidebar view's sidebar its own bar: the title area its page names the application with - its title,
    /// else the application's name, and its picture as the mark - in the colors its path declares,
    /// the toggle hiding the sidebar, where the sidebar view offers it, and the actions of the sidebar's part last.
    /// Design: docs/design/platforms/android/pages.md#a-sidebar-view
    private func refreshSidebarBar() {
        guard let split = view as? AndroidSidebarView else { return }
        // Tabs with none to show have the bar for the application's name and the toggle.
        let page = element.sidebarPage
        let application = host?.runtime.core.applicationName ?? ""
        let area = page?.titleArea(applicationName: application)
        let colors = page?.barColors ?? element.barColors

        var content = AndroidBarView.Content()
        content.title = page == nil ? application : area?.title ?? ""
        content.mark = area?.icon
        content.background = colors.background
        content.foreground = BandTextColor.color(on: colors.background, written: colors.foreground)
        content.endButton = element.offersSidebarToggle ? .sidebar : .none
        let items = Self.fill(&content, with: page?.chromeActions ?? ChromeActions(), menus: [])
        let bar = split.drawer.bar(taking: AndroidBarView.Words(on: colors.background))
        bar.show(content)
        bar.showSearch(page?.chromeActions.search?.android.layoutItem?.view)
        Self.offer(items, on: bar)
        bar.onEndButton = { [weak self] in self?.changeSidebarVisibility(to: false) }
    }

    /// Shows on a sidebar view's detail - a page, or the tab shown of tabs - its column's bar, as a stack's top page's: its title
    /// or the view standing in for it, its colors, the actions of the detail's part and its menus, and first the sidebar's
    /// toggle while the sidebar does not stand beside it, where the sidebar view offers it. A stack in the tab shown brings the bar
    /// itself, and the column has none.
    /// Design: docs/design/platforms/android/pages.md#a-sidebar-view
    private func refreshDetailBar() {
        guard let split = view as? AndroidSidebarView, split.framesDetail,
              let detail = element.arrangedChildren.dropFirst().first
        else { return }
        split.detailColumn.setShowsBar(detail.showsTheStacksBar)
        guard detail.showsTheStacksBar else { return Self.offer([], on: split.detailColumn.bar) }
        // Tabs with none to show have the bar for the toggle alone.
        let page = detail.visiblePage
        let colors = page?.barColors ?? detail.barColors

        var content = AndroidBarView.Content()
        let named = detail.titledPage ?? page
        let titled = named?.value(.showsTitle)?.bool != false
        content.title = titled ? named?.value(PageElementContract.title.token)?.string ?? "" : nil
        content.background = colors.background
        content.foreground = BandTextColor.color(on: colors.background, written: colors.foreground)
        let items = Self.fill(&content, with: page?.chromeActions ?? ChromeActions(), menus: page?.chromeMenus.menus ?? [])
        content.navigation = !sidebarStandsBeside && element.offersSidebarToggle ? .sidebar : .none

        let bar = split.detailColumn.bar(taking: AndroidBarView.Words(on: colors.background))
        bar.show(content)
        bar.showSearch(page?.chromeActions.search?.android.layoutItem?.view)
        Self.offer(items, on: bar)
        bar.onNavigation = { [weak self] in
            guard let self, let split = view as? AndroidSidebarView else { return }
            changeSidebarVisibility(to: !split.isPresented)
        }
    }

    /// The words of the bar this sidebar view's detail stands under at the window's top; nil where it shows none there - an
    /// inset around the sidebar view stands above it.
    var detailBarsWords: AndroidBarView.Words? {
        guard let split = view as? AndroidSidebarView, split.framesDetail, split.detailColumn.showsBar,
              !element.arrangementSides.contains(where: { $0.shows && $0.side == .top }) else { return nil }
        return split.detailColumn.bar.words
    }

    /// Whether this sidebar view's sidebar shows beside its detail, its toggle on its own bar.
    private var sidebarStandsBeside: Bool {
        (view as? AndroidSidebarView).map { !$0.overlays && $0.isPresented } ?? false
    }

    /// Shows a page's bar at its foot (`.toolbar(.bottom)`): Android's toolbar holding its actions as a stack's bar does.
    /// Design: docs/design/platforms/android/pages.md#the-bar-at-the-foot
    func showFootBar() {
        guard let page = view as? AndroidPageView else { return }
        var content = AndroidBarView.Content()
        content.title = nil
        let actions = element.chromeBottomActions
        let items = Self.fill(&content, with: actions, menus: [])
        guard let toolbar = page.showFootBar(actions.holdsNothing ? nil : content) else { return }
        toolbar.showSearch(actions.search?.android.layoutItem?.view)
        Self.offer(items, on: toolbar)
    }

    /// Shows a toolbar standing in content: its own groups on Android's toolbar, as a page's foot shows its
    /// actions, in the look the bar wears.
    /// Design: docs/design/platforms/android/pages.md#a-toolbar-standing-in-content
    func showToolbar(on bar: AndroidBarView) {
        var content = AndroidBarView.Content()
        content.title = nil
        content.background = bar.content.background
        let actions = element.toolbarActions
        let items = Self.fill(&content, with: actions, menus: [])
        bar.show(content)
        bar.showSearch(actions.search?.android.layoutItem?.view)
        Self.offer(items, on: bar)
        bar.requestLayout()
    }

    /// Refreshes the bar of every stack and the row of every tabbed view in this arrangement of pages.
    func refreshBars() {
        guard NodeType.pageTypes.contains(type) else { return }

        if type == .tabView { refreshTabs() }
        refreshBar()
        arranged.forEach { $0.refreshBars() }
    }

    /// The sidebar view whose detail this arrangement stands in, through any stack or tab on the way.
    private var enclosingSplit: AndroidElement? {
        var child: AndroidElement = self
        while let parent = child.element.placingParent?.android {
            if parent.type == .sidebarView { return parent.arranged.first === child ? nil : parent }
            guard NodeType.pageTypes.contains(parent.type) else { return nil }
            child = parent
        }
        return nil
    }
}
