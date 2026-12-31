// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One window element shown in the browser's window: what the host layer says it shows, and the one chrome it
/// composes - its bar, and the title the browser shows on its tab - in step with the element as the tree changes.
/// Design: docs/design/platforms/web/runtime.md#the-window
@MainActor
final class WebWindowController {
    /// The window element shown.
    private(set) weak var element: MountedElement?

    let window = WebWindow()

    /// What the window shows, by the host layer's rule.
    let shownWindow = ShownWindow()

    /// A sheet for each page the window's views present, the last shown on top.
    private(set) var sheets: [(element: MountedElement, sheet: WebSheet)] = []

    private unowned let runtime: HostRuntime

    /// Whether the page's own entry stands on the browser's history - while the window offers a way back - and
    /// whether the browser's history moving next is the page's own going back over it.
    private var holdsHistory = false
    private var leavesHistory = false

    /// The page's own goings back over its entry that windows since closed asked for and the browser has yet to
    /// tell: the browser's history is the page's, so whichever window hears one next, none is the user's.
    private static var unclaimedLeaves = 0

    /// What the window hears the browser's history move by, until it closes.
    private var historyListener: Int32 = 0

    init(_ element: MountedElement, runtime: HostRuntime) {
        self.element = element
        self.runtime = runtime
        window.bar.onBack = { [weak self] in self?.goBack(in: runtime) }
        window.bar.onToggle = { [weak self] in self?.toggleSidebar(in: self?.shownWindow.arrangement) }
        historyListener = WebRelay.listener { [weak self] in self?.historyMoved() }
        WebRelay.listenToHistory(historyListener)
    }

    /// Keeps the page's own entry on the browser's history while the window offers a way back, and none while not.
    /// Design: docs/design/platforms/web/pages.md#the-browsers-way-back
    private func followHistory() {
        let offers = shownWindow.backNavigation != nil
        if offers, !holdsHistory {
            holdsHistory = true
            WebRelay.pushHistory()
        } else if !offers, holdsHistory {
            holdsHistory = false
            leavesHistory = WebRelay.backHistory()
        }
    }

    /// The browser's history moved: its way back took the page's entry, and the window goes back a step - or the
    /// page's own going back over it, or the browser's way forward onto it, which the window follows as it can.
    private func historyMoved() {
        if leavesHistory {
            leavesHistory = false
            return
        }
        if Self.unclaimedLeaves > 0 {
            Self.unclaimedLeaves -= 1
            return
        }
        if holdsHistory {
            holdsHistory = false
            goBack(in: runtime)
        } else {
            holdsHistory = true
            followHistory()
        }
    }

    /// Shows what the element asks for now; a sidebar view shown is given its first room.
    func present(_ element: MountedElement, in runtime: HostRuntime) {
        self.element = element
        let changes = shownWindow.show(element, in: runtime.sessionPhases)
        if let traits = changes.traits {
            window.frame.setBackground(traits.background.painted)
            window.frame.style("--stateui-ground-color", WebCSS.fill(traits.background.painted))
            WebRelay.keepPageColor(Self.pageColor(traits.background))
            groundTheSurfacesOverThePage(element)
        }
        if let (_, arrangement) = changes.arrangement { window.show(arrangement?.web.standingView) }
        if let overlays = changes.overlays { window.showOverlays(overlays.compactMap(\.web.view)) }
        if let pages = changes.sheets { showSheets(pages) }
        if changes.sheets != nil || changes.sheetOverlays != nil { laySheetOverlays() }
        for page in element.pages { page.web.showFootBar() }
        adaptSidebar()
    }

    /// Lays each sheet's own overlays over it, a sheet shown anew included.
    /// Design: docs/design/platforms/web/pages.md#overlays
    private func laySheetOverlays() {
        for (page, sheet) in sheets {
            let overlays = shownWindow.sheetOverlays.first { $0.sheet === page }?.overlays ?? []
            sheet.showOverlays(overlays.compactMap(\.web.view))
        }
    }

    /// The sidebar view shown is given its first room, where it has not had one.
    func adaptSidebar() {
        (shownWindow.arrangement?.web.view as? WebSidebarView)?.adapt()
    }

    /// The color the page wears under the window, and keeps for its next start: the window's own where it is one
    /// opaque color - what Safari takes above the page and around its bars, once, at the first paint - and none
    /// where it is translucent, a blur or the platform's own.
    /// Design: docs/design/platforms/web/pages.md#the-color-under-the-window
    static func pageColor(_ background: HostMaterial) -> String? {
        guard background.blur == nil, background.glass == nil, case .solid(let color) = HostBrush(background.paint),
              color.color?.alpha == 255
        else { return nil }
        return WebCSS.color(color)
    }

    /// Stands the surfaces over the page on the window's background as it changes: its sheets, and its sidebar views'
    /// sidebars over the detail (`overlaidGround`).
    /// Design: docs/design/host/pages.md#a-pages-ground
    private func groundTheSurfacesOverThePage(_ element: MountedElement) {
        for (page, sheet) in sheets { sheet.stand(on: page.overlaidGround) }
        for split in element.sidebarViews {
            (split.web.view as? WebSidebarView)?.ground(
                beside: split.sidebarMaterial(over: false), over: split.sidebarMaterial(over: true))
        }
    }

    /// Keeps a sheet for each page presented, in its order, by the host layer's rule (`SheetChange`): a sheet gone
    /// closes, the top first, and one new is shown over those before it.
    /// Design: docs/design/platforms/web/pages.md#sheets
    private func showSheets(_ pages: [MountedElement]) {
        let change = SheetChange(from: sheets, to: pages) { $0.element === $1 && $1.web.standingView === $0.sheet.page }
        for entry in change.leaving {
            // A page the tree keeps as its sheet closes moves out with it; the tree lets it go once it is out.
            guard entry.element.lifecycle == .exiting else {
                entry.sheet.close()
                continue
            }
            entry.element.web.closingSheet = entry.sheet
            entry.sheet.moveOut { [weak page = entry.element] in page?.sheetWent() }
        }
        sheets.removeLast(sheets.count - change.kept)
        for page in change.coming {
            guard let view = page.web.standingView else { continue }
            let sheet = WebSheet(page: view)
            sheet.onClosedByUser = { [weak self] in self?.dismissTopSheet() }
            sheet.bar.onBack = { [weak self] in
                guard let self else { return }
                goBack(in: runtime)
            }
            sheet.bar.onToggle = { [weak self, weak page] in self?.toggleSidebar(in: page) }
            sheet.stand(on: page.overlaidGround)
            sheet.present()
            sheets.append((page, sheet))
        }
    }

    /// Whether a sheet of `page` stands over the window.
    func presents(_ page: MountedElement) -> Bool { sheets.contains { $0.element === page } }

    /// Closes the window, the sheets over it first, the top one first - a sheet is a modal dialog of the page's, which
    /// would hold every page after it still - and stops hearing the page's history.
    func close() {
        for entry in sheets.reversed() { entry.sheet.close() }
        sheets = []
        window.close()
        WebRelay.forget(historyListener)
        if leavesHistory { Self.unclaimedLeaves += 1 }
    }

    /// The user took the top sheet away: false is written onto its state.
    private func dismissTopSheet() {
        guard let element, !shownWindow.sheets.isEmpty else { return }
        runtime.goBack(.dismissSheets(Array(shownWindow.sheets.suffix(1))), in: element)
    }

    /// Writes the window's chrome on its bar and each sheet's on the sheet's - their tabbed views' strips in their
    /// bars' colors - and names the tab after the page the user sees and the site.
    /// Design: docs/design/platforms/web/pages.md#the-windows-bar
    func refreshChrome() {
        guard let element else { return }
        let chrome = WindowChrome(window: element, arrangement: shownWindow.arrangement)
        var title = chrome.title ?? ""
        let split = chrome.sidebarView?.web.view as? WebSidebarView
        window.bar.show(chrome, title: title, sidebar: split?.isPresented, split: split)
        let page = shownWindow.arrangement?.visiblePage
        window.bar.follow(page: page, sidebar: shownWindow.arrangement?.sidebarPage)
        let needsBar = page?.standsUnderABar == true || (chrome.showsTitle && !title.isEmpty)
            || !chrome.actions.holdsNothing || !chrome.menus.menus.isEmpty
        window.bar.setShown(page?.value(.showsNavigationBar)?.bool ?? needsBar)
        for tabs in shownWindow.arrangement?.tabViewsShown ?? [] { tabs.web.showBarColors() }
        for (page, sheet) in sheets {
            for tabs in page.tabViewsShown { tabs.web.showBarColors() }
            let own = WindowChrome(window: element, arrangement: page)
            let named = own.title ?? ""
            let columns = own.sidebarView?.web.view as? WebSidebarView
            sheet.bar.show(own, title: named, sidebar: columns?.isPresented, split: columns)
            sheet.bar.follow(page: page.visiblePage, sidebar: page.sidebarPage)
            // A sheet has no bar of its own: a stack in it brings one, offering the close unless its page says not.
            sheet.bar.setShown(page.bringsABar)
            sheet.offersClose(page.offersClose)
            sheet.fits(SheetSizeArithmetic.asks(page))
            if !named.isEmpty { title = named }
        }
        WebRelay.setTitle(Self.tab(page: title, site: WebRelay.siteName))
        followHistory()
    }

    /// What the tab says: the page's title beside the site's name, either alone where the other is none or the
    /// same.
    /// Design: docs/design/platforms/web/pages.md#the-tab
    static func tab(page: String, site: String) -> String {
        if site.isEmpty { return page }
        if page.isEmpty || page == site { return site }
        return "\(page) - \(site)"
    }

    /// Goes the way back the window offers: a stack's top page, or the top sheet.
    /// Design: docs/design/host/pages.md#the-way-back
    func goBack(in runtime: HostRuntime) {
        guard let element, let way = shownWindow.backNavigation else { return }
        runtime.goBack(way, in: element)
    }

    /// Shows or hides the sidebar of the sidebar view the window shows, as the user does.
    private func toggleSidebar(in arrangement: MountedElement?) {
        guard let element, let split = WindowChrome(window: element, arrangement: arrangement).sidebarView,
              let view = split.web.view as? WebSidebarView
        else { return }
        view.userPresents(!view.isPresented)
        refreshChrome()
    }
}
