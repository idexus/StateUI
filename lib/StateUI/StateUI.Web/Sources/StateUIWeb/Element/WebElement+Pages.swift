// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements on the Web: a stack's pages in their cell, a sidebar view's panes, and the user's
/// choices handed to the host layer, which tells the pages and the states.
/// Design: docs/design/platforms/web/pages.md
extension WebElement {
    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (view as? WebSidebarView)?.isPresented
    }

    /// The sheet's one bar shows both columns', and stands where a stack brings it.
    func showsInASheetTheTopItems(of page: MountedElement) -> Bool { element.bringsABar }

    /// The tab the user selected on a tabbed view, which the tree may not say yet.
    var selectedTabIndex: Int? {
        (view as? WebTabView)?.selection.selected
    }

    /// Stands an arrangement's pages where they go: a stack's one over another, a sidebar view's in its panes.
    func arrangePages() -> Bool {
        let arranged = element.arrangedChildren.compactMap(\.web.placedElement).map { item in
            (view: item.standingView!, values: { [weak item] in item?.element.layoutValues ?? LayoutValues() })
        }
        switch view {
        case let stack as WebNavigationStackView:
            stack.show(
                arranged.map(\.0),
                leaving: element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { page in
                    page.web.standingView.map { (page.mount, $0) }
                },
                presented: element.presentedMounts { $0.web.placedElement?.element.mount }.mounts)
        case let split as WebSidebarView:
            split.sidebar.setItems(Array(arranged.prefix(1)))
            split.detail.setItems(Array(arranged.dropFirst().prefix(1)))
        case let tabs as WebTabView:
            tabs.setTabs(arranged.map(\.0))
        default:
            return false
        }
        return true
    }

    /// Paints a tabbed view's strip in the colors of the bar on its path, as they stand now.
    /// Design: docs/design/host/pages.md#the-bar-a-path-declares
    func showBarColors() {
        (view as? WebTabView)?.showColors(background: element.barColors.background, foreground: element.barColors.foreground)
    }

    /// Keeps a tabbed view and a sidebar view with the tree: the tabs named and the one the tree asks for shown, the
    /// sidebar as the tree says - at once the first time - and what the user chooses heard.
    func followPages(changed: Set<PropertyKey>, wasDescribed: Bool) {
        if let tabs = view as? WebTabView {
            let shownInstead = tabs.show(
                element.shownTabs, requested: element.whole(.selectedTab), among: element.arrangedChildren.map(\.id))
            if let shownInstead { host?.runtime.tabShownInstead(element, shownInstead) }
            tabs.onSelection = { [weak self] previous, selected in self?.tabSelected(from: previous, to: selected) }
        }
        guard let split = view as? WebSidebarView else { return }
        if let host {
            split.slide(on: host.runtime.sidebarSlides, mount: element.mount)
            split.layouts = host.runtime.travelingLayouts
            split.reducesMotion = host.runtime.reducesMotion
        }
        let mounted = element
        split.detailElement = { [weak mounted] in mounted?.arrangedChildren.dropFirst().first }
        split.onPresentationChanged = { [weak self] presented in self?.sidebarChanged(to: presented) }
        if changed.contains(.showsSidebar) {
            split.present(element.value(.showsSidebar)?.bool == true, moves: wasDescribed)
        }
        if !changed.isDisjoint(with: MountedElement.sidebarMaterials) {
            split.ground(beside: element.sidebarMaterial(over: false), over: element.sidebarMaterial(over: true))
            host?.refreshChrome()
        }
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func tabSelected(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    /// The sidebar showed or hid: the host layer tells its page and the state, and the chrome follows.
    private func sidebarChanged(to presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
        host?.refreshChrome()
    }
}
