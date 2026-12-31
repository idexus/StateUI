// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a page gives the chrome it stands under, the same on every host - a window's one chrome, or a header bar of
/// its own: its actions, its menus, and its bar's colors and title area.
/// Design: docs/design/host/pages.md#the-windows-chrome
extension MountedElement {
    /// Whether a bar stands around this page or these tabs: a stack's or a column's, whatever tabs stand between.
    /// Design: docs/design/host/pages.md#a-page-that-stands-alone
    public var standsUnderABar: Bool {
        var holder = holdingArrangement
        while let tabs = holder, tabs.type == .tabView { holder = tabs.holdingArrangement }
        return holder != nil
    }

    /// Whether this page stands on no bar but one of its own: alone in its window or its sheet, or in a tab of tabs that stand
    /// alone there. A stack's page stands on its stack's bar, and a sidebar view's on its column's.
    /// Design: docs/design/host/pages.md#a-page-that-stands-alone
    public var standsAlone: Bool { type == PageContract.nodeType && !standsUnderABar }

    /// Whether this page stands alone with content for a top bar of its own.
    public var showsItsOwnBar: Bool { standsAlone && !chromeActions.holdsNothing }

    /// Whether this arrangement, in a sheet, stands items for a top bar nowhere: only a stack brings a sheet one, and a host
    /// whose columns stand under bars of their own shows theirs.
    /// Design: docs/design/host/pages.md#sheets
    var losesItsItemsInASheet: Bool {
        // A stack there hiding its bar leaves its items out as it does in a window.
        guard visibleNavigationStack == nil else { return false }
        return [visiblePage, sidebarPage].compactMap { $0 }.contains { page in
            (page.standsAlone || !native.showsInASheetTheTopItems(of: page)) && !page.actions(on: .top).holdsNothing
        }
    }

    /// The groups of items on the bars the user meets in this window: those of its front arrangement's page - the top sheet's,
    /// else the window's - and of its sidebar's page while the sidebar shows.
    var groupsOnShownBars: Set<ObjectIdentifier> {
        let sheet = tree?.presentedSheets(in: self).last
        let front = sheet ?? arrangedChildren.first { NodeType.pageTypes.contains($0.type) }
        let pages = [front?.visiblePage, front?.sidebarIsVisible == true ? front?.sidebarPage : nil].compactMap { $0 }
        let groups = pages.flatMap { page in
            (sheet?.native.showsInASheetTheTopItems(of: page) == false ? [] : page.chromeActions.groups)
                + page.chromeBottomActions.groups
        }
        return Set(groups.map(ObjectIdentifier.init))
    }

    /// This page's actions for its chrome: its own groups, and under a sidebar view its part of the sidebar view's one
    /// bar - the sidebar view's groups and the other column's page's standing there; none where the page hides its bar, or
    /// stands alone in a sheet.
    /// Design: docs/design/host/pages.md#a-pages-actions
    public var chromeActions: ChromeActions {
        guard value(.showsNavigationBar)?.bool != false, !standsAlone || enclosing(type: .sheet) == nil else {
            return ChromeActions()
        }
        return actions(on: .top)
    }

    /// This page's actions for the bar at its foot (`.toolbar(.bottom)`), by the rules of its top bar's; a search among
    /// them where the top bar holds none.
    /// Design: docs/design/host/pages.md#a-pages-actions
    public var chromeBottomActions: ChromeActions {
        let bar = actions(on: .bottom)
        guard bar.search != nil, chromeActions.search != nil else { return bar }
        Complaints.say(ChromeActions.bothBarsSearchWords)
        return bar.withoutSearch()
    }

    /// This page's actions for the bar at `edge`.
    private func actions(on edge: ToolbarEdge) -> ChromeActions {
        let onEdge = { (declared: [ChromeActions.Declared]) in
            declared.filter { ($0.element.value(.barEdge).flatMap(ToolbarEdge.init(memberValue:)) ?? .top) == edge }
        }
        // A search is one field: one declared around this page, or in the pane beside it, stands on the page shown alone.
        // Design: docs/design/host/pages.md#a-bars-search
        let isShown = isShownByItsArrangements
        let shared = { (declared: [ChromeActions.Declared]) in
            isShown ? declared : declared.filter { !ChromeActions.holdsSearch($0.element) }
        }
        guard let (split, pane) = splitBarPane else {
            return ChromeActions(
                onEdge(shared(arrangementsGroups(as: .detail)) + ownGroups(as: .detail)), pane: nil, sidebarShown: true,
                holdsSearch: edge == .bottom)
        }
        let other = (pane == .sidebar ? split.arrangedChildren.dropFirst().first : split.arrangedChildren.first)?
            .visiblePage
        // The other column's page, and the stacks and tabs around it, declare for this part of the bar too - by name, or as
        // the sidebar's part moves here with it.
        let otherPane: SidebarViewPane = pane == .sidebar ? .detail : .sidebar
        let (stacks, across) = (arrangementsGroups(as: pane), other?.arrangementsGroups(as: otherPane) ?? [])
        let outermost = ((stacks + across).map(\.depth).min() ?? 0) - 1
        let around = split.slots.filter { $0.type == .toolbarGroup }.map {
            ChromeActions.Declared($0, depth: outermost, declarersPane: .detail)
        }
        let others = across + (other?.ownGroups(as: otherPane) ?? [])
        return ChromeActions(
            onEdge(shared(around + stacks) + ownGroups(as: pane) + shared(others)), pane: pane, sidebarShown: split.sidebarIsVisible,
            holdsSearch: edge == .bottom)
    }

    /// The groups the stacks and tabs around this page declare for every page they show, their pane unsaid being
    /// `pane`: further out than the page's own, the outermost at the edge.
    /// Design: docs/design/host/pages.md#a-pages-actions
    private func arrangementsGroups(as pane: SidebarViewPane) -> [ChromeActions.Declared] {
        let arrangements = arrangementsAround.filter { $0.type == .navigationStack || $0.type == .tabView }
        return arrangements.enumerated().flatMap { index, arrangement in
            arrangement.slots.filter { $0.type == .toolbarGroup }.map {
                ChromeActions.Declared($0, depth: index - arrangements.count, declarersPane: pane)
            }
        }
    }

    /// The groups this page's own tree declares, their pane unsaid being `pane`.
    private func ownGroups(as pane: SidebarViewPane) -> [ChromeActions.Declared] {
        declarations(.toolbarGroup).map { ChromeActions.Declared($0.element, depth: $0.depth, declarersPane: pane) }
    }

    /// The sidebar view whose bar this page stands under, and its pane: the nearest around it up to its window or
    /// sheet, the sidebar's pane for a page of its sidebar; nil where none stands around it.
    public var splitBarPane: (split: MountedElement, pane: SidebarViewPane)? {
        var (child, each) = (self, parent)
        while let element = each, element.type != .window, element.type != .sheet {
            if element.type == .sidebarView {
                return (element, element.children.first === child ? .sidebar : .detail)
            }
            (child, each) = (element, element.parent)
        }
        return nil
    }

    /// Whether every arrangement around this page shows it (`shows`): the top of each stack, the selected tab, a split
    /// view's sidebar while it shows - each by the branch it holds the page in.
    private var isShownByItsArrangements: Bool {
        var (child, each) = (self, parent)
        while let element = each, element.type != .window, element.type != .sheet {
            if !element.slots.contains(where: { $0 === child }), !element.shows(child) { return false }
            (child, each) = (element, element.parent)
        }
        return true
    }

    /// The menus this page's window shows on its menu bar while the page is shown, composed from its path.
    public var chromeMenus: ChromeMenus {
        ChromeMenus(declared(.menuBar))
    }

    /// Whether this action's words stand on its bar: beside its picture or alone where it says so, and always where
    /// it has no picture.
    public var showsActionWords: Bool { textAndIconShown(onABar: true).text }

    /// Whether this action's picture stands on its bar: unless it says its words alone, and always where it has no
    /// words.
    public var showsActionPicture: Bool { textAndIconShown(onABar: true).icon }

    /// The colors this element's bar is painted in - its material as a host that blurs nothing paints it - and what
    /// stands on it in: each the nearest declared on its path, itself included.
    /// Design: docs/design/host/pages.md#the-bar-a-path-declares
    public var barColors: (background: MemberValue?, foreground: MemberValue?) {
        (barMaterial.painted, barValue(.barForegroundColor))
    }

    /// The bar's colors where a movement carrying them lands - what a host painting its bar only at rest shows, never
    /// a color on its way.
    /// Design: docs/design/platforms/gtk/motion.md#what-moves
    public var restingBarColors: (background: MemberValue?, foreground: MemberValue?) {
        (HostMaterial(barValue(.barBackground, atRest: true)).painted, barValue(.barForegroundColor, atRest: true))
    }

    /// What this element's bar is made of, the nearest declared on its path; empty for the platform's own.
    /// Design: docs/design/host/pages.md#the-bar-a-path-declares
    public var barMaterial: HostMaterial {
        HostMaterial(barValue(.barBackground))
    }

    /// Where this page's title stands on its bar, as it says; `.automatic` where it says nothing.
    public var titlePosition: TitlePosition {
        value(.titlePosition)?.enumeration.flatMap(TitlePosition.init(rawValue:)) ?? .automatic
    }

    /// How this element's bar's items stand, found as its bar's colors; `.automatic` where none is declared.
    public var barItemLook: BarItemLook { itemLook(.barItemLook) }

    /// The same of the bar at its foot, a value of its own.
    public var bottomBarItemLook: BarItemLook { itemLook(.bottomBarItemLook) }

    private func itemLook(_ member: PropertyKey) -> BarItemLook {
        barValue(member)?.enumeration.flatMap(BarItemLook.init(rawValue:)) ?? .automatic
    }

    /// The room between this element's bar's groups, found as its bar's colors; nil for the host's own.
    public var barGroupSpacing: Double? { barValue(.barGroupSpacing)?.number }

    /// The same of the bar at its foot, a value of its own.
    public var bottomBarGroupSpacing: Double? { barValue(.bottomBarGroupSpacing)?.number }

    /// The tabbed views this arrangement of pages shows, itself first where it is one, through its pages and the
    /// arrangements in them: each wears the colors of the bar on its path, so a window's chrome shown again paints
    /// them again - a theme or a state moving those colors reaches no tabbed view any other way.
    /// Design: docs/design/host/pages.md#the-bar-a-path-declares
    public var tabViewsShown: [MountedElement] {
        var shown: [MountedElement] = type == .tabView ? [self] : []
        for child in arrangedChildren where NodeType.pageTypes.contains(child.type) { shown += child.tabViewsShown }
        return shown
    }

    /// What this page's bar says where it names the application - a sidebar's page's: its title, else the
    /// application's `applicationName`, and its picture.
    /// Design: docs/design/host/pages.md#a-pages-title-area
    public func titleArea(applicationName: String) -> WindowChrome.TitleArea {
        let title = barTitle(applicationName: applicationName)
        return WindowChrome.TitleArea(
            title: title.isEmpty ? nil : title, icon: HostPicture(value(.icon)))
    }

    /// `member` of the bar: this element's own where it declares one, else the nearest arrangement's whose bar it
    /// wears - around it, and a sidebar's own sidebar view; where a movement carrying it lands, `atRest`.
    public func barValue(_ member: PropertyKey, atRest: Bool = false) -> MemberValue? {
        ([self] + barArrangements.reversed()).lazy.compactMap { element in
            (atRest ? element.destination(member) : nil) ?? element.value(member)
        }.first
    }
}
