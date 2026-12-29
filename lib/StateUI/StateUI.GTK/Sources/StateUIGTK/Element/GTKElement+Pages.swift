// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements on GTK: the chrome each page's header bar shows - its title, its
/// actions, whether it offers the way back - and the user's choices handed to the host layer, which tells the pages
/// and the states.
/// Design: docs/design/platforms/gtk/pages.md
extension GTKElement {
    /// What stands in a frame of its own, with a header bar: a page, and a tabbed view.
    static let framedTypes: Set<NodeType> = [.page, .tabView]

    /// The tab the user selected on a tabbed view, which the host layer shows.
    var selectedTabIndex: Int? {
        (view as? GTKTabView)?.selection.selected
    }

    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (view as? GTKSidebarView)?.isPresented
    }

    // MARK: - The header bar

    /// What a framed element's header bar shows. A page's own: its title, its actions as the host layer
    /// orders them, whether its bar shows and whether it offers the way back. A tabbed view's: the selected tab's
    /// page's, named by the page that names the window (`titledPage`), its switcher beneath the bar - over one of tabs in
    /// the tab - whether or not the page shows its bar.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    var chrome: GTKPageChrome {
        if type == .tabView {
            // Over a tab that is a stack the stack's page shows the bar, the tabs beneath it (`composeChrome`).
            guard element.visibleNavigationStack == nil else {
                var chrome = GTKPageChrome()
                chrome.showsBar = false
                chrome.barStandsElsewhere = true
                return chrome
            }
            var chrome = element.selectedTab?.gtk.chrome ?? GTKPageChrome()
            chrome.title = WindowChrome.title(of: element.titledPage, in: element.enclosing(type: .window)) ?? ""
            chrome.showsTitle = element.titledPage?.value(.showsTitle)?.bool != false
            if let tabs = view as? GTKTabView { chrome.tabRows.insert(tabs.switcher, at: 0) }
            chrome.showsBar = chrome.showsBar && value(.showsNavigationBar)?.bool != false
            chrome.offersBack = chrome.offersBack && value(.showsBackButton)?.bool != false
            (chrome.barBackground, chrome.barForeground) = element.restingBarColors
            return chrome
        }

        var chrome = GTKPageChrome()
        chrome.title = element.barTitle(applicationName: host?.runtime.core.applicationName ?? "")
        chrome.showsTitle = value(.showsTitle)?.bool != false
        chrome.page = view as? GTKPageView
        chrome.showsBar = value(.showsNavigationBar)?.bool != false
        chrome.offersBack = value(.showsBackButton)?.bool != false
        chrome.offersClose = element.enclosing(type: .sheet) == nil || element.offersItsSheetsClose
        (chrome.barBackground, chrome.barForeground) = element.restingBarColors

        let actions = element.chromeActions
        chrome.leading = BarPart.groups(of: actions.start, leavingRoomOn: "GNOME's header bar").map { $0.map(GTKToolbarAction.init) }
        chrome.trailing = BarPart.groups(of: actions.end, leavingRoomOn: "GNOME's header bar").map { $0.map(GTKToolbarAction.init) }
        chrome.overflow = actions.overflowSections.map { $0.map(GTKToolbarAction.init) }
        chrome.search = actions.search?.gtk.view
        chrome.foot = GTKBottomToolbarActions(element.chromeBottomActions)
        if !chrome.foot.isEmpty { chrome.foot.inSidebar = element.splitBarPane?.pane == .sidebar }
        // GNOME keeps no Edit menu of its own: one the page joins holds the field's undoing, clipboard and selection.
        chrome.mainMenu = element.chromeMenus
            .editing(CoreLink().editWords, redo: KeyboardShortcut("z", modifiers: [.primary, .shift])).menus
        return chrome
    }

    /// Writes each framed element's chrome on its header bar, through this arrangement and every one it holds;
    /// `sidebar` shows a sidebar view's sidebar, and `tabs` the switchers of the tabbed views around it, from the header bar of
    /// the page the user sees in it.
    func composeChrome(showingSidebar sidebar: (shows: Bool, toggle: () -> Void)? = nil, tabs: [GTKView] = []) {
        switch type {
        case .navigationStack:
            guard let navigation = view as? GTKNavigationStackView else { return }
            let pages = arranged
            for (index, (page, bars)) in zip(pages, navigation.pageBars).enumerated() {
                var chrome = page.chrome
                let isTop = index == pages.count - 1
                // The page on top goes back where the whole path under it lets it, a stack in it with nothing left to pop.
                if isTop, index > 0 { chrome.offersBack = element.backStack(underABar: false) === element }
                // Tabs with a stack in the one shown leave the bar, and what stands on it, to that stack.
                let passesOn = isTop && chrome.barStandsElsewhere
                if isTop, !passesOn {
                    chrome.sidebar = sidebar
                    chrome.tabRows.insert(contentsOf: tabs, at: 0)
                }
                bars.show(chrome)
                navigation.describe(
                    bars, title: page.element.visiblePage?.value(PageElementContract.title.token)?.string ?? "", canPop: chrome.offersBack)
                page.composeChrome(showingSidebar: passesOn ? sidebar : nil, tabs: passesOn ? tabs : [])
            }
        case .sidebarView:
            guard let split = view as? GTKSidebarView else { return }
            groundSidebar()
            let shows = element.sidebarIsVisible
            // The sidebar's toggle on the detail's bar, where the sidebar view offers it.
            let showing: (shows: Bool, toggle: () -> Void)? = element.offersSidebarToggle
                ? (shows, { [weak self] in self?.changeSidebarVisibility(to: !shows) })
                : nil
            if let sidebar = arranged.first {
                split.sidebarBars?.show(sidebar.chrome)
                sidebar.composeChrome()
            }
            if let detail = arranged.dropFirst().first {
                if let bars = split.detailBars {
                    var chrome = detail.chrome
                    chrome.sidebar = showing
                    bars.show(chrome)
                    detail.composeChrome(showingSidebar: chrome.showsBar ? nil : showing)
                } else {
                    detail.composeChrome(showingSidebar: showing)
                }
            }
        case .tabView:
            let handsDown = element.visibleNavigationStack != nil
            let own = (view as? GTKTabView).map { [$0.switcher as GTKView] } ?? []
            element.selectedTab?.gtk.composeChrome(
                showingSidebar: handsDown ? sidebar : nil, tabs: handsDown ? tabs + own : [])
        default:
            break
        }
    }

    /// Keeps an arrangement's own parts with the tree: a stack hears the user take its top page away, a tabbed view
    /// names its tabs and hears the user select one, a sidebar view shows its sidebar as the tree says.
    func arrangePages(changed: Set<PropertyKey>) {
        switch type {
        case .navigationStack:
            (view as? GTKNavigationStackView)?.onPopped = { [weak self] remaining in self?.userPopped(remaining: remaining) }
        case .tabView:
            guard let tabs = view as? GTKTabView else { return }
            if let shownInstead = tabs.show(
                element.shownTabs, requested: element.whole(.selectedTab),
                among: element.arrangedChildren.map(\.id)) {
                host?.runtime.tabShownInstead(element, shownInstead)
            }
            tabs.onSelection = { [weak self] previous, selected in self?.tabSelected(from: previous, to: selected) }
        case .sidebarView:
            guard let split = view as? GTKSidebarView else { return }
            split.onPresentationChanged = { [weak self] presented in self?.sidebarChanged(to: presented) }
            split.layouts = host?.runtime.travelingLayouts
            let mounted = element
            split.detailElement = { [weak mounted] in mounted?.arrangedChildren.dropFirst().first }
            if changed.contains(.showsSidebar) { split.present(value(.showsSidebar)?.bool == true) }
        default:
            break
        }
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func tabSelected(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    // MARK: - The way back, and the sidebar

    /// The user took the stack's top pages away - the back button, the swipe, the keys: the host layer tells the
    /// path how long it is now.
    private func userPopped(remaining: Int) {
        guard type == .navigationStack else { return }
        host?.runtime.stackPopped(element, staying: remaining)
    }

    /// The user showed or hid a sidebar view's sidebar through a header bar's button.
    func changeSidebarVisibility(to presented: Bool) {
        guard type == .sidebarView, let split = view as? GTKSidebarView, split.isPresented != presented else { return }

        split.present(presented)
        sidebarChanged(to: presented)
    }

    /// The sidebar showed or hid: the host layer tells its page and the state, and the chrome follows.
    func sidebarChanged(to presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
        host?.refreshChrome()
    }

    /// Stands a sidebar view's sidebar on its materials - GTK blurs nothing inside a window, so a blur stands as its
    /// color.
    func groundSidebar() {
        guard let split = view as? GTKSidebarView else { return }
        let color = { (over: Bool) in
            self.element.sidebarMaterial(over: over).painted.flatMap { GTKBrush($0).firstColor }
        }
        split.grounds = (color(false), color(true))
    }
}
