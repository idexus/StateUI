// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements on UIKit: each held by a controller of UIKit's own, the bar a page shows, and the
/// user's choices handed to the host layer, which tells the pages and the states.
/// Design: docs/design/platforms/uikit/pages.md
extension UIKitElement {
    /// The controller an arrangement of pages is: a stack's, a tabbed view's, a sidebar view's.
    func makeController() -> UIViewController? {
        switch type {
        case .navigationStack: UIKitNavigationController()
        case .tabView: UIKitTabBarController()
        case .sidebarView: UIKitSidebarViewController()
        default: nil
        }
    }

    /// The tab the user selected on a tabbed view, which the host layer shows.
    var selectedTabIndex: Int? {
        (controller as? UIKitTabBarController)?.selection.selected
    }

    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (controller as? UIKitSidebarViewController)?.isPresented
    }

    // MARK: - The bar

    var menusInOverflow: [MenuEntry] {
        UIDevice.current.userInterfaceIdiom == .phone ? element.chromeMenus.menus : []
    }

    /// What a page's bar shows: its title, the line under it and the colors its path declares, its
    /// actions as the host layer orders them, and whether the bar shows and offers the way back. A tabbed view's:
    /// its selected tab's page's, titled as the host layer names it (`titledPage`) - tabs on a stack by their own
    /// title, else by the page beneath.
    /// Design: docs/design/platforms/uikit/pages.md#the-bar
    var chrome: UIKitPageChrome {
        if type == .tabView {
            // Of a tab holding a stack the stack's own bar shows all but the tabs' title.
            let holdsAStack = element.visibleNavigationStack != nil
            let page = holdsAStack ? nil : element.selectedTab?.visiblePage
            var chrome = page?.uiKit.chrome ?? UIKitPageChrome()
            // The bar is the tabs' and outlives the page asking for the close; with no tab the stack they stand on says it.
            let holder = element.placingParent?.type == .navigationStack ? element.placingParent : nil
            let closes = page?.offersItsSheetsClose ?? (!holdsAStack && holder?.offersClose == true)
            chrome.closes = closes ? { [weak self] in self?.closeItsSheet() } : nil
            chrome.title = element.titledPage?.value(PageElementContract.title.token)?.string ?? ""
            chrome.showsTitle = element.titledPage?.value(.showsTitle)?.bool != false
            chrome.titlePosition = element.titledPage?.titlePosition ?? .automatic
            return chrome
        }

        var chrome = UIKitPageChrome()
        chrome.title = element.barTitle(applicationName: host?.runtime.core.applicationName ?? "")
        chrome.showsTitle = value(.showsTitle)?.bool != false
        chrome.titlePosition = element.titlePosition
        chrome.showsBar = value(.showsNavigationBar)?.bool != false
        chrome.offersBack = value(.showsBackButton)?.bool != false
        chrome.backButtonTitle = value(.backButtonTitle)?.string
        (chrome.barBackground, chrome.barForeground) = element.barColors
        chrome.barMaterial = element.barMaterial
        let actions = element.chromeActions
        chrome.leadingActions = Self.groups(actions.start, rooms: false)
        chrome.actions = Self.groups(actions.end, rooms: false)
        chrome.overflow = actions.overflowSections.map { $0.map(Self.action) }
        let menus = menusInOverflow
        if !menus.isEmpty { chrome.overflow.append(menus.map(UIKitToolbarAction.submenu)) }
        let search = actions.search ?? (Self.systemStandsTheFootsSearch ? element.chromeBottomActions.search : nil)
        chrome.search = search.flatMap { search in
            (search.uiKit.view as? UIKitBarSearchView).map { bar in
                bar.onRested = { [weak self] in self?.composeChrome() }
                return search.uiKit.searchController(of: bar)
            }
        }
        chrome.searchStandsAtTheFoot = search != nil && actions.search == nil
        chrome.searchCollapses = search?.alwaysCollapses == true
        if element.offersItsSheetsClose { chrome.closes = { [weak self] in self?.closeItsSheet() } }
        return chrome
    }

    /// What the bar at a page's foot shows: its actions as the host layer orders them (`chromeBottomActions`). A tabbed
    /// view's: its selected tab's page's, nothing where that page stands in a stack of its own, whose bar shows them.
    /// Design: docs/design/platforms/uikit/pages.md#the-bar-at-the-foot
    var toolbar: UIKitBottomToolbar {
        if type == .tabView {
            guard element.visibleNavigationStack == nil, let page = element.selectedTab?.visiblePage else {
                return UIKitBottomToolbar()
            }
            var toolbar = page.uiKit.toolbar
            toolbar.showsAgain = { [weak self] in self?.composeChrome() }
            return toolbar
        }
        var toolbar = Self.toolbar(element.chromeBottomActions)
        toolbar.systemStandsItsSearch = Self.systemStandsTheFootsSearch
        toolbar.showsAgain = { [weak self] in self?.composeChrome() }
        return toolbar
    }

    /// Whether the system stands a page's search among the items of the bar at its foot: a phone's.
    static var systemStandsTheFootsSearch: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    /// The bar `actions` make, for a page's foot and for a toolbar standing in content alike.
    static func toolbar(_ actions: ChromeActions) -> UIKitBottomToolbar {
        UIKitBottomToolbar(
            leadingActions: groups(actions.start, rooms: true), actions: groups(actions.end, rooms: true),
            overflow: actions.overflowSections.map { $0.map(action) },
            freeRoom: BarFreeRoom(start: actions.start, end: actions.end))
    }

    /// A run of a bar as UIKit holds it: each group its actions; room the toolbar's own flexible or fixed space where
    /// the bar keeps it (`rooms`), the navigation bar keeping its own.
    /// Design: docs/design/host/pages.md#room-on-a-bar
    static func groups(_ parts: [BarPart], rooms: Bool) -> [[UIKitToolbarAction]] {
        parts.compactMap { part in
            switch part {
            case .group(let items): return items.map(action)
            case .space:
                if rooms { return [.room(width: part.fixedWidth)] }
                BarPart.roomLeftOut(on: "UIKit's navigation bar")
                return nil
            case .search(let search):
                return (search.uiKit.view as? UIKitBarSearchView).map {
                    [.search($0, of: search.uiKit, collapses: search.alwaysCollapses)]
                }
            }
        }
    }

    /// The user pressed the way back on this stack's bar where a stack around it pops: that one is a page shorter.
    private func popAround() {
        guard let popped = element.stackItsBarPops, let window = element.enclosing(type: .window) else { return }
        host?.runtime.goBack(.pop(popped), in: window)
    }

    /// The user pressed the bar's close button: the sheet the page's stack stands in goes, false onto its state.
    private func closeItsSheet() {
        guard let way = element.closingItsSheet, let window = element.enclosing(type: .window) else { return }
        host?.runtime.goBack(way, in: window)
    }

    /// A page's action as the bar takes it, read as a menu's entry is (`MenuEntry`).
    private static func action(_ item: MountedElement) -> UIKitToolbarAction {
        let entry = MenuEntry.entry(of: item)
        return UIKitToolbarAction(
            title: entry.title, icon: entry.icon, isEnabled: entry.isEnabled, isDestructive: entry.isDestructive,
            identifier: entry.identifier, perform: { [weak item] in item?.uiKit.choose() }, element: item.uiKit,
            isOn: item.type == .toolbarToggle ? entry.isOn == true : nil, isLabel: item.type == .toolbarLabel,
            menu: menu(of: item), showsPicture: item.showsActionPicture)
    }

    /// The menu a bar's button opens, read as a button's is (`ButtonMenu`); nil for one holding none.
    private static func menu(of item: MountedElement) -> UIKitToolbarMenu? {
        let opening = ButtonMenu.opening(of: item)
        guard opening != .none else { return nil }
        return UIKitToolbarMenu(
            opening: opening, entries: ButtonMenu.entries(of: item), inOverflow: ButtonMenu.inOverflow(item))
    }

    /// Writes the bar of every page in this arrangement and every one it holds.
    func composeChrome() {
        switch type {
        case .page:
            showBars()
        case .tabView:
            showBars()
            let tabs = controller as? UIKitTabBarController
            // A tab bar wears the colors of the bar on its path, which a theme or a state moves on an element above.
            // Design: docs/design/host/pages.md#the-bar-a-path-declares
            tabs?.showColors(material: element.barMaterial, foreground: element.barColors.foreground)
            arranged.forEach { $0.composeChrome() }
            tabs?.showBars()
        case .navigationStack:
            (controller as? UIKitNavigationController)?.showTopsBar()
            arranged.forEach { $0.composeChrome() }
        case .sidebarView:
            // Release the search item from its old toolbar before the other column takes it.
            // Design: docs/design/platforms/uikit/pages.md#the-bars-search
            var columns = arranged
            if element.sidebarIsVisible { columns.reverse() }
            columns.forEach { $0.composeChrome() }
            let lonePages = (controller as? UIKitSidebarViewController)?.lonePages
            lonePages?.sidebar.showBars()
            lonePages?.detail.showBars()
        default:
            break
        }
    }

    /// Whether this element's bars are its own to compose. Tabs on a stack or in a column show their page's there, the page
    /// composing none; tabs in neither stand on no bar, and each page of theirs keeps its own.
    /// Design: docs/design/platforms/uikit/pages.md#the-bar-at-the-foot
    private var composesItsBars: Bool {
        switch type {
        case .tabView: element.standsUnderABar
        case .page: element.holdingArrangement?.type != .tabView || element.standsAlone
        default: true
        }
    }

    /// Shows this page's bars, its top one and the one at its foot, where they are its own to compose.
    private func showBars() {
        guard let controller = standingController, composesItsBars else { return }
        var chrome = chrome
        // Of a page the More list shows the list's bar has the way back: to the list, not off the stack under the tabs.
        if (self.controller as? UIKitTabBarController)?.showsAListedTab == true { chrome.offersBack = false }
        // On a More list the list's own bar, over the stack's, has the way back: to the list.
        if let stack = element.placingParent, let popped = stack.stackItsBarPops, popped !== stack,
           (stack.uiKit.controller as? UIKitNavigationController)?.standsOnAMoreList(under: popped.uiKit.controller) != true {
            chrome.popsAround = (popped.backWords, { [weak self] in self?.element.placingParent?.uiKit.popAround() })
        }
        let item = controller.navigationItem
        let navigation = controller.navigationController
        func apply() {
            chrome.show(
                on: item, in: navigation?.navigationBar,
                barSize: UIKitNavigationController.barBackground(of: controller),
                buttons: &barButtonsSaid)
            toolbar.show(on: controller, for: self)
        }

        // A search under a visible title changes the page's safe area.
        // Design: docs/design/platforms/uikit/pages.md#the-bars-search
        guard let navigation, barButtonsSaid != nil,
              (item.searchController == nil) != (chrome.search == nil),
              !chrome.searchStandsAtTheFoot, !item.searchBarPlacementAllowsToolbarIntegration,
              navigation.navigationBar.topItem === item, navigation.navigationBar.window != nil,
              navigation.transitionCoordinator == nil, host?.reducesMotion() == false else {
            apply()
            return
        }
        UIView.animate(withDuration: TimeInterval(UINavigationController.hideShowBarDuration),
                       delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            apply()
            navigation.view.layoutIfNeeded()
        }
    }

    // MARK: - The arrangement

    /// Keeps an arrangement's controller with the tree: a stack's pages, a tabbed view's tabs, a sidebar view's two
    /// columns and its sidebar as the tree says.
    func arrangePages(changed: Set<PropertyKey>) {
        // Its insets come and go with its own patch, whoever holds it.
        if container != nil { _ = standingController }
        switch type {
        case .navigationStack:
            guard let navigation = controller as? UIKitNavigationController else { return }
            navigation.onPopped = { [weak self] staying in self?.userPopped(staying: staying) }
            navigation.showsBar = { [weak self] shown in
                self?.arranged.first { $0.standingController === shown }?.element.showsTheStacksBar ?? true
            }
            navigation.onBarResized = { [weak self] in self?.paintBarsGradientAgain() }
            // A page comes in wearing its own bar: UIKit takes the bar's look as the move starts, which a layout in
            // the same turn - a sidebar going - can start before the window's chrome is composed.
            arranged.forEach { $0.composeChrome() }
            navigation.setPages(arranged.compactMap(\.standingController), reducingMotion: host?.reducesMotion() ?? true)
        case .tabView:
            guard let tabs = controller as? UIKitTabBarController else { return }
            // A tab's page keeps its navigation controller while it stands alone there.
            let alone = arranged.map(\.element).filter(\.standsAlone).map { ($0.id, tabs.lonePages[$0.id] ?? UIKitLonePage()) }
            tabs.lonePages = Dictionary(uniqueKeysWithValues: alone)
            let shownInstead = tabs.show(
                zip(arranged, element.shownTabs).compactMap { tab, shown in
                    let lone = tabs.lonePages[tab.element.id]?.standing(tab.element) { $0.showsItsOwnBar }
                    return (lone ?? tab.standingController).map { (tab.element.id, $0, shown) }
                },
                requested: element.whole(.selectedTab))
            if let shownInstead { host?.runtime.tabShownInstead(element, shownInstead) }
            tabs.onSelection = { [weak self] previous, selected in self?.tabSelected(from: previous, to: selected) }
            tabs.onBarResized = { [weak self] in self?.paintBarsGradientAgain() }
            tabs.onListed = { [weak self] in self?.composeChrome() }
        case .sidebarView:
            guard let split = controller as? UIKitSidebarViewController else { return }
            let columns = element.arrangedChildren
            split.show(
                sidebar: split.lonePages.sidebar.standing(columns.first, types: [.tabView]) { $0.showsTheStacksBar },
                detail: split.lonePages.detail.standing(columns.dropFirst().first, types: [.tabView]) { $0.showsTheStacksBar })
            split.onPresentationChanged = { [weak self] presented in self?.sidebarChanged(to: presented) }
            if let host { split.slide(on: host.runtime.sidebarSlides, mount: element.mount) }
            if changed.contains(.showsSidebar) { split.present(value(.showsSidebar)?.bool == true) }
            offerSidebarToggle()
            if !changed.isDisjoint(with: MountedElement.sidebarMaterials) {
                split.paintsSidebar = element.paintsSidebar
                split.showPageBackgrounds()
            }
        default:
            break
        }
    }

    /// Offers UIKit's own sidebar button on the sidebar view's bars, unless the sidebar view says it offers none.
    func offerSidebarToggle() {
        guard let split = controller as? UIKitSidebarViewController else { return }
        let toggle: UISplitViewController.DisplayModeButtonVisibility = element.offersSidebarToggle ? .automatic : .never
        if split.displayModeButtonVisibility != toggle { split.displayModeButtonVisibility = toggle }
    }

    /// Lets the arrangement's controller say nothing more, as the element leaves the tree.
    func releasePages() {
        (controller as? UIKitNavigationController)?.onPopped = nil
        (controller as? UIKitNavigationController)?.onBarResized = nil
        (controller as? UIKitTabBarController)?.onSelection = nil
        (controller as? UIKitTabBarController)?.onBarResized = nil
        (controller as? UIKitTabBarController)?.onListed = nil
        (controller as? UIKitSidebarViewController)?.onPresentationChanged = nil
        (controller as? UIKitSidebarViewController)?.stopSliding()
    }

    /// The arrangement's bar took another width: a gradient on it is drawn again for the size it stands at now.
    func paintBarsGradientAgain() {
        guard HostBrush(element.barMaterial.painted).isGradient else { return }
        composeChrome()
    }

    /// The user took the stack's top pages away: the host layer tells the path how long it is now.
    private func userPopped(staying: Int) {
        host?.runtime.stackPopped(element, staying: staying)
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func tabSelected(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    /// The sidebar showed or hid: the host layer tells its page and the state.
    private func sidebarChanged(to presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
    }
}
#endif
