// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Pages and their arrangements on WinUI: a tabbed view's row and a sidebar view's pane kept with the tree, and the
/// user's choices on them handed to the host layer, which tells the pages and the states.
/// Design: docs/design/platforms/winui/pages.md
extension WinUIElement {
    /// The tab the user selected on a tabbed view, which the host layer shows.
    var selectedTabIndex: Int? {
        (view as? WinUITabView)?.selection.selected
    }

    /// Whether a sidebar view's sidebar shows on screen.
    var showsSidebar: Bool? {
        (view as? WinUISidebarView)?.isPresented
    }

    /// The sheet's head shows the visible page's, and stands where a stack brings it.
    func showsInASheetTheTopItems(of page: MountedElement) -> Bool { element.bringsABar && element.visiblePage === page }

    /// Keeps an arrangement's own parts with the tree: a tabbed view's row, a sidebar view's sidebar.
    func arrangePages(changed: Set<PropertyKey>) {
        switch type {
        case .tabView:
            guard let tabs = view as? WinUITabView else { return }
            tabs.tabsShownByWindow = element.tabsStandInWindow
            if let shownInstead = tabs.show(
                element.shownTabs, requested: element.whole(.selectedTab),
                among: element.arrangedChildren.map(\.id)) {
                host?.runtime.tabShownInstead(element, shownInstead)
            }
            tabs.onSelection = { [weak self] previous, selected in self?.tabSelected(from: previous, to: selected) }
        case .sidebarView:
            guard let split = view as? WinUISidebarView else { return }
            if let host { split.slide(on: host.runtime.sidebarSlides, mount: element.mount) }
            split.layouts = host?.runtime.travelingLayouts
            let mounted = element
            split.detailElement = { [weak mounted] in mounted?.arrangedChildren.dropFirst().first }
            // The split's first room is decided inside a layout pass, and said once the pass is over.
            split.onPresentationChanged = { [weak self] presented in
                WinUIRuntime.afterLayout { [weak self] in self?.sidebarShown(presented) }
            }
            if changed.contains(.showsSidebar) { split.present(value(.showsSidebar)?.bool == true) }
            groundSidebar()
        default:
            break
        }
    }

    /// The user selected another tab: the host layer tells the pages and the state, and shows the chrome again.
    private func tabSelected(from previous: Int, to selected: Int) {
        host?.runtime.tabSelected(element, from: previous, to: selected)
    }

    /// The user showed or hid a sidebar view's sidebar through the window's chrome.
    func changeSidebarVisibility(to presented: Bool) {
        guard type == .sidebarView, let split = view as? WinUISidebarView, split.isPresented != presented else { return }

        split.present(presented)
        sidebarShown(presented)
    }

    /// The sidebar showed or hid: the host layer tells its page and the state, and the chrome follows.
    private func sidebarShown(_ presented: Bool) {
        host?.runtime.sidebarShown(element, presented)
        host?.refreshWindowChrome()
    }
}
