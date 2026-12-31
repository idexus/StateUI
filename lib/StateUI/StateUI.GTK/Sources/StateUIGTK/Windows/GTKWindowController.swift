// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// One window element shown in a GTK window: what the host layer says it shows - its arrangement of pages, its
/// overlays, its size, its bounds and whether its scene hides it - and the chrome on its
/// pages' header bars, in step with the element as the tree changes.
/// Design: docs/design/platforms/gtk/runtime.md#the-window
@MainActor
final class GTKWindowController {
    /// The window element shown.
    private(set) weak var element: MountedElement?

    /// The GTK window it is shown in.
    let window: GTKWindow

    /// What the window shows, by the host layer's rule.
    let shownWindow = ShownWindow()

    /// A sheet for each page the window's views present, the last shown on top.
    private(set) var sheets: [(element: MountedElement, sheet: GTKSheet)] = []

    /// The shortcuts of the window's bar items and menu bar entries.
    let shortcuts: GTKWindowShortcuts

    /// The keys a view takes, before the widget holding the focus has them.
    let keys: GTKWindowKeys

    private weak var runtime: HostRuntime?

    init(_ element: MountedElement, application: UnsafeMutablePointer<GtkApplication>) {
        self.element = element
        window = GTKWindow(application: application)
        shortcuts = GTKWindowShortcuts(on: window.widget)
        keys = GTKWindowKeys(on: window.widget)
        shortcuts.onPressed = { [weak self] in self?.choose(by: $0) == true }
        keys.onPressed = { [weak self] pressed in
            guard let self else { return false }
            if let pressed, take(pressed) { return true }
            // The window's shortcuts are those in sight as the key goes down: it reaches their controller next.
            self.element.map { self.shortcuts.hold(KeyboardShortcuts.stated(under: $0)) }
            return false
        }
    }

    /// Shows what the element asks for now. The host layer tells the page the user sees and the window made before
    /// the window is first shown.
    func present(_ element: MountedElement, in runtime: HostRuntime) {
        self.element = element
        self.runtime = runtime
        let changes = shownWindow.show(element, in: runtime.sessionPhases)
        if let traits = changes.traits {
            window.setBackground(traits.background.painted)
            // The surfaces over the page stand on it too: the sheets, and the sidebars over the detail.
            for (page, sheet) in sheets { sheet.stand(on: page.overlaidGround) }
            for split in element.sidebarViews { (split.native as? GTKElement)?.groundSidebar() }
        }
        if let frame = changes.frame { window.request(frame) }
        if let sizeLimits = changes.sizeLimits { window.bound(sizeLimits) }
        if let hidden = changes.hidden { window.setHidden(hidden) }
        if let (_, arrangement) = changes.arrangement {
            if let arrangement, GTKElement.framedTypes.contains(arrangement.type) {
                window.show(page: arrangement.gtk.standingView)
            } else {
                window.show(arrangement?.gtk.standingView)
            }
        }
        if let pages = changes.sheets { showSheets(pages, in: runtime) }
        if changes.sheets != nil || changes.sheetOverlays != nil { laySheetOverlays() }
        if let overlays = changes.overlays { window.showOverlays(overlays.compactMap(\.gtk.view)) }
    }

    /// Asks each sheet for its page's size in the room the window gives now: after a render, and as the window is
    /// laid out at a size of its own - one it was not asked for.
    /// Design: docs/design/platforms/gtk/pages.md#sheets
    func fitSheets() {
        for (page, sheet) in sheets {
            let room = GTKSheet.room(in: window)
            sheet.stand(at: SheetSizeArithmetic.size(of: page, in: room, foot: sheet.frame?.footHeight ?? 0) { width in
                page.gtk.layoutItem?.size(offered: width) ?? Size(width: 0, height: 0)
            })
        }
    }

    /// Keeps a sheet for each page presented, in its order, by the host layer's rule (`SheetChange`): a sheet gone
    /// closes, the top first, and one new is shown over those before it.
    /// Design: docs/design/platforms/gtk/pages.md#sheets
    private func showSheets(_ pages: [MountedElement], in runtime: HostRuntime) {
        let change = SheetChange(from: sheets, to: pages) { $0.element === $1 && $1.gtk.standingView === $0.sheet.page }
        for entry in change.leaving { entry.sheet.close() }
        sheets.removeLast(sheets.count - change.kept)
        for page in change.coming {
            guard let view = page.gtk.standingView else { continue }
            // A page and a tabbed view in the frame the bar at the foot and the switcher stand in.
            let sheet = GTKSheet(page: view, framed: GTKElement.framedTypes.contains(page.type))
            sheet.onClosedByUser = { [weak self] in self?.dismissTopSheet(in: runtime) }
            sheet.stand(on: page.overlaidGround)
            sheet.present(over: window)
            sheets.append((page, sheet))
        }
    }

    /// Lays each sheet's own overlays over it, a sheet shown anew included.
    /// Design: docs/design/platforms/gtk/pages.md#the-windows-overlays
    private func laySheetOverlays() {
        for (page, sheet) in sheets {
            let overlays = shownWindow.sheetOverlays.first { $0.sheet === page }?.overlays ?? []
            sheet.showOverlays(overlays.compactMap(\.gtk.view))
        }
    }

    /// The user took the top sheet away - Escape, its close button: false is written onto its state.
    private func dismissTopSheet(in runtime: HostRuntime) {
        guard let element, !shownWindow.sheets.isEmpty else { return }
        runtime.goBack(.dismissSheets(Array(shownWindow.sheets.suffix(1))), in: element)
    }

    /// Writes every shown page's chrome on its header bar, and names the window after the page the user sees.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func refreshChrome() {
        guard let element else { return }

        let arrangement = shownWindow.arrangement?.gtk
        if let arrangement, GTKElement.framedTypes.contains(arrangement.type) {
            window.pageBars?.show(arrangement.chrome)
        }
        arrangement?.composeChrome()
        for (page, sheet) in sheets {
            var chrome = page.gtk.chrome
            // A sheet has no header bar of its own: its tabs' switcher and the bar at its page's foot show without one.
            if chrome.showsBar, !page.bringsABar { (chrome.showsBar, chrome.barStandsElsewhere) = (false, true) }
            sheet.frame?.show(chrome)
            sheet.setTitle(page.visiblePage?.value(PageElementContract.title.token)?.string ?? chrome.title)
            page.gtk.composeChrome()
        }
        // The bar at a page's foot is a part of its sheet's size.
        fitSheets()
        window.setTitle(WindowChrome(window: element, arrangement: shownWindow.arrangement).title)
    }

    /// A key a view takes, sent to it (`KeyPresses`): the view holding the focus, or for Escape a divider the hand
    /// moves on the page in front - and a shortcut stated more than once, sent by the host layer before GTK hands it
    /// to a button's own controller. Whether one took it.
    /// Design: docs/design/types/keyboard.md#on-each-platform
    private func take(_ pressed: KeyboardShortcut) -> Bool {
        guard let element, let runtime else { return false }
        let focus = gtk_widget_get_root(window.widget).flatMap { gtk_root_get_focus($0) }
        let holder = KeyPresses.holder(under: element) { held in
            guard let focus, let widget = (held.native as? GTKElement)?.view?.widget else { return false }
            return focus == widget || gtk_widget_is_ancestor(focus, widget) != 0
        }
        let typing = GTKShortcuts.typing(in: window.widget)
        return KeyPresses.press(
            pressed.key, modifiers: pressed.modifiers, focused: holder, page: shownWindow.frontPage, typing: typing,
            in: runtime)
            // A key the list holding the keyboard takes goes on to its own controller, before any window shortcut.
            || !KeyboardShortcuts.listTakes(pressed, focused: holder)
            && KeyboardShortcuts.pressStatedTwice(pressed, under: element, in: runtime, typing: typing, focused: holder)
    }

    /// A toggle, a bar's item or a menu bar's entry reached by a shortcut pressed in the window
    /// (`KeyboardShortcuts.act`), unless it gives way to typing while a field is typed into; a button's shortcut is its
    /// own controller's. Whether one took it.
    private func choose(by shortcut: KeyboardShortcut) -> Bool {
        guard let element, let runtime,
              let target = KeyboardShortcuts.target(of: shortcut, under: element), target.type != .button,
              !KeyboardShortcuts.givesWay(shortcut, to: GTKShortcuts.typing(in: window.widget))
        else { return false }
        KeyboardShortcuts.act(on: target, in: runtime)
        return true
    }

    /// Goes the way back the window offers (`ShownWindow.backNavigation`), as the user does: a stack's top page goes
    /// in GTK first, the path then told; a sheet goes through the host layer. Whether there was one.
    /// Design: docs/design/host/pages.md#the-way-back
    func goBack(in runtime: HostRuntime) -> Bool {
        guard let element, let way = shownWindow.backNavigation else { return false }
        switch way {
        case .pop(let stack):
            return (stack.gtk.view as? GTKNavigationStackView)?.popByUser() ?? false
        case .dismissSheets:
            runtime.goBack(way, in: element)
            return true
        }
    }
}
