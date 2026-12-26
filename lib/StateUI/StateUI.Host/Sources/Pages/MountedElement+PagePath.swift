// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an arrangement of pages shows, the same on every host: a stack's top page, the selected tab, a sidebar view's
/// detail and, while it shows, its sidebar.
/// Design: docs/design/host/pages.md#the-page-path
extension MountedElement {
    /// The page the user sees in this arrangement: a stack's top, the selected tab, a sidebar view's detail.
    public var visiblePage: MountedElement? {
        switch type {
        case .page: self
        case .navigationStack: arrangedChildren.last?.visiblePage
        case .tabView: selectedTab?.visiblePage
        case .sidebarView: arrangedChildren.dropFirst().first?.visiblePage
        default: nil
        }
    }

    /// Whether this element shows `child`, one of its own: an arrangement those of `shownChildren` - a tabbed view
    /// with no tab every one - a popover what it holds while it asks to show, anything else each child it holds.
    public func shows(_ child: MountedElement) -> Bool {
        switch type {
        case .navigationStack, .sidebarView: shownChildren.contains { $0 === child.placed }
        case .tabView: selectedTab.map { $0 === child.placed } ?? true
        case .popover: asksToShow
        default: true
        }
    }

    /// The page a sidebar view's sidebar shows - its page, or a stack's top there; nil for any other element.
    public var sidebarPage: MountedElement? {
        type == .sidebarView ? arrangedChildren.first?.visiblePage : nil
    }

    /// The page whose title names the window while this arrangement shows: the visible page, but tabs on a stack are
    /// its last place and name the window by their own title, else by the page beneath - their pages name their tabs
    /// alone; nil for none.
    /// Design: docs/design/host/pages.md#the-windows-chrome
    public var titledPage: MountedElement? {
        switch type {
        case .page: return self
        case .navigationStack: return arrangedChildren.last?.titledPage
        case .sidebarView: return arrangedChildren.dropFirst().first?.titledPage
        case .tabView:
            if let tab = selectedTab, tab.type != .page { return tab.titledPage }
            guard let stack = placingParent, stack.type == .navigationStack else { return selectedTab }
            if value(PageElementContract.title.token) != nil { return self }
            let pages = stack.arrangedChildren
            let place = pages.firstIndex { $0 === self } ?? 0
            return place > 0 ? pages[place - 1].titledPage : selectedTab
        default: return nil
        }
    }

    /// The stack around the visible page, the innermost of those on the path - tabs a stack pushed hold stacks of their own.
    public var visibleNavigationStack: MountedElement? {
        switch type {
        case .navigationStack: arrangedChildren.last?.visibleNavigationStack ?? self
        case .tabView: selectedTab?.visibleNavigationStack
        case .sidebarView: arrangedChildren.dropFirst().first?.visibleNavigationStack
        default: nil
        }
    }

    /// Whether a sheet showing this arrangement shows a bar: a sheet has none of its own, and a stack on its visible
    /// path brings one, where its top page keeps it.
    /// Design: docs/design/host/pages.md#sheets
    public var bringsABar: Bool {
        visibleNavigationStack.map { $0.arrangedChildren.last?.keeps(.showsNavigationBar) != false } ?? false
    }

    /// Whether nothing from the page this arrangement shows up to the arrangement itself says false to `property`.
    private func keeps(_ property: PropertyKey) -> Bool {
        var each = visiblePage
        while let element = each {
            if element.value(property)?.bool == false { return false }
            each = element === self ? nil : element.placingParent
        }
        return true
    }

    /// Whether the bar a sheet showing this arrangement shows offers a button closing the sheet: the bar a stack in it
    /// brings, where the page it shows says nothing against it.
    /// Design: docs/design/host/pages.md#sheets
    public var offersClose: Bool {
        guard bringsABar else { return false }
        // Tabs with none to show say nothing against it.
        return visiblePage?.offersItsSheetsClose ?? (enclosing(type: .sheet) != nil)
    }

    /// The way back closing the sheet this element stands in - what its bar's close button takes; nil outside one.
    public var closingItsSheet: BackNavigation? {
        enclosing(type: .sheet)?.children.first.map { .dismissSheets([$0]) }
    }

    /// Whether this page's bar offers the button closing the sheet its stack stands in: a page of a stack in a sheet,
    /// the page of a tab or a detail on one with it, saying nothing against it.
    /// Design: docs/design/host/pages.md#sheets
    public var offersItsSheetsClose: Bool {
        guard type == .page, value(.showsCloseButton)?.bool != false else { return false }

        var child = self
        while let holder = child.placingParent {
            switch holder.type {
            case .navigationStack: return holder.enclosing(type: .sheet) != nil
            case .tabView: child = holder
            case .sidebarView where holder.arrangedChildren.first !== child: child = holder
            default: return false
            }
        }
        return false
    }

    /// Whether the stack this element stands on shows its bar over it: over a page that keeps its bar, and over an
    /// arrangement only where the page it shows stands in no stack of its own - that stack's bar is the one.
    public var showsTheStacksBar: Bool {
        // Tabs with none to show leave their stack its bar with the way back, their column its own with the sidebar's toggle.
        guard let page = visiblePage else {
            return visibleNavigationStack == nil && [.navigationStack, .sidebarView].contains(placingParent?.type)
        }
        guard page.value(.showsNavigationBar)?.bool != false else { return false }
        return type == .page || visibleNavigationStack == nil
    }

    /// The first tabbed view on the visible page path.
    public var visibleTabView: MountedElement? {
        switch type {
        case .tabView: self
        case .navigationStack: arrangedChildren.last?.visibleTabView
        case .sidebarView: arrangedChildren.dropFirst().first?.visibleTabView
        default: nil
        }
    }

    /// What this arrangement shows while it is shown itself: a stack's top page, the selected tab, a sidebar view's
    /// detail and - while it shows - its sidebar.
    public var shownChildren: [MountedElement] {
        switch type {
        case .navigationStack: arrangedChildren.last.map { [$0] } ?? []
        case .tabView: selectedTab.map { [$0] } ?? []
        case .sidebarView:
            Array(arrangedChildren.dropFirst().prefix(1)) + (sidebarIsVisible ? Array(arrangedChildren.prefix(1)) : [])
        default: []
        }
    }

    /// The tab a tabbed view shows: the one the user selected, else the one the tree says, within the tabs.
    public var selectedTab: MountedElement? {
        let tabs = arrangedChildren
        guard !tabs.isEmpty else { return nil }

        let selected = native.selectedTabIndex ?? whole(.selectedTab) ?? 0
        return tabs[min(max(selected, 0), tabs.count - 1)]
    }

    /// Whether a sidebar view shows its sidebar: as it stands on screen, else as the tree says.
    public var sidebarIsVisible: Bool {
        native.showsSidebar ?? (value(.showsSidebar)?.bool == true)
    }

    /// The visible stack whose top page can go back: more than one page, and a top showing its bar and its way back.
    public var visibleBackStack: MountedElement? { backStack(underABar: true) }

    /// The stack the way back on this stack's bar pops: its own, or while it stands at its root under the visible path
    /// of a stack around it - in the tab shown of tabs that stack pushed - the one that path pops; nil for none, and
    /// where the bar in sight is another stack's.
    /// Design: docs/design/host/pages.md#the-way-back
    public var stackItsBarPops: MountedElement? {
        guard type == .navigationStack, visibleNavigationStack === self else { return nil }
        let outermost = arrangementsAround.first { $0.type == .navigationStack && $0.visibleNavigationStack === self }
        return (outermost ?? self).visibleBackStack
    }

    /// What this stack's way back says: the words the page under its top gives it (`.backButtonTitle`), else the
    /// platform's own.
    public var backWords: String {
        arrangedChildren.dropLast().last?.value(.backButtonTitle)?.string ?? tree?.core.chromeWords.back ?? ""
    }

    /// The innermost stack on the visible path with a page to pop, where what it shows keeps its way back and, `underABar`, its
    /// bar: the page pushed in the tab shown goes before the tabs themselves, which another stack pushed.
    /// Design: docs/design/host/pages.md#the-way-back
    public func backStack(underABar: Bool) -> MountedElement? {
        guard let stack = pushedStack, let top = stack.arrangedChildren.last, top.keeps(.showsBackButton),
              !underABar || top.keeps(.showsNavigationBar)
        else { return nil }
        return stack
    }

    /// Whether the visible path has a page to pop, which it or what stands around it says has no way back.
    var refusesItsWayBack: Bool { pushedStack != nil && backStack(underABar: false) == nil }

    private var pushedStack: MountedElement? {
        switch type {
        case .navigationStack: arrangedChildren.last?.pushedStack ?? (children.count > 1 ? self : nil)
        case .tabView: selectedTab?.pushedStack
        case .sidebarView: arrangedChildren.dropFirst().first?.pushedStack
        default: nil
        }
    }

    /// Whether a tabbed view's tabs stand in its window's row: the first tabbed view down the window's stacks and split
    /// view details - never one in a sidebar, in a tab of another, in a sheet or in content. A sidebar view's sidebar
    /// is its first child as written, which holds while the children are still being made.
    public var tabsStandInWindow: Bool {
        guard type == .tabView else { return false }

        var child = self
        while let parent = child.parent {
            switch parent.type {
            case .window: return true
            case .navigationStack, .anchor: break
            case .sidebarView where parent.writingOrder[child.id] != 0: break
            default: return false
            }
            child = parent
        }
        return false
    }
}
