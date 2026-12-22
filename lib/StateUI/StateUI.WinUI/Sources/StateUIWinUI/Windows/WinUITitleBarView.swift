// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// The one chrome of a StateUI window: WinUI's `TitleBar`. WinUI owns placement, overflow, the caption buttons and
/// dragging the window; StateUI owns what stands on it - its way back and sidebar toggle as the bar's own buttons,
/// an action as a button of the command bar at its edge.
/// Design: docs/design/platforms/winui/pages.md#the-windows-chrome
@MainActor
final class WinUITitleBarView: WinUIView {
    /// The chrome the bar shows, as it was last composed.
    private(set) var chrome = WinUIWindowChrome()

    /// The actions on the bar.
    private var actions = WinUIToolbarActions(bar: .titleBar)

    /// The actions as they were last drawn, in reading order, those behind "more" last.
    var drawn: [WinUIToolbarAction] { actions.drawn }

    /// Whether each action drawn stands behind "more", in the order of `drawn`.
    var drawnBehindMore: [Bool] { actions.drawnBehindMore }

    init() {
        super.init { number in stateui_winui_title_bar_make(number) }
    }

    /// Shows `chrome`, writing only the parts that changed.
    func apply(_ chrome: WinUIWindowChrome) {
        self.chrome = chrome

        // The bar's material: a color, or the in-app acrylic for a blur.
        let ground = WinUIGround(chrome.material)
        // Words on a bar the tree paints - its title and its actions: the color written, else light on a dark one
        // and dark on a light one (`BandTextColor`).
        let foreground = BandTextColor.color(on: chrome.background, written: chrome.foreground)?.argb
        // The bar's own theme: dark for light words on a dark bar.
        let theme: Theme? = chrome.background.flatMap(BandTextColor.light(on:)).map { $0 ? .dark : .light }
        // A title area stands in the title's place, as an application names itself on WinUI's title bar; else the
        // page's title.
        let area = chrome.titleArea
        let icon = WinUIStrings.lines(WinUIPictures.lines(area?.icon))
        let title = area?.title ?? (chrome.showsTitle ? chrome.title : "")
        // A gradient over the bar's box, in the ground's place.
        let gradient = HostBrush(chrome.background).isGradient ? WinUIBrush(chrome.background) : .none
        gradient.withRelayBrush(over: Size(width: 0, height: 0)) { painted in
            stateui_winui_title_bar_set(
                handle, title, icon, chrome.back != nil, chrome.sidebarToggle != nil, ground.kind,
                ground.argb, ground.opacity, ground.tintOpacity, painted, foreground != nil, foreground ?? 0,
                theme?.rawValue ?? 0)
        }

        let folded = foldsSearch()
        actions.show(
            leading: chrome.leading, trailing: chrome.trailing + (folded ? [[magnifier]] : []), overflow: chrome.overflow,
            on: handle)
        let standing = folded ? nil : chrome.search
        if standing !== standingSearch { stateui_winui_title_bar_set_search(handle, standing?.handle) }
        standingSearch = standing
    }

    /// The search standing in the bar's middle, and the one the bar follows as it folds; nil for none.
    private weak var standingSearch: WinUIView?
    private weak var followedSearch: WinUISearchFieldView?

    /// How a search that always collapses stands: its magnifier among the bar's actions until it is opened.
    private var searchFold = BarSearchFold()

    /// Whether the chrome's search stands as its magnifier, following one that may.
    private func foldsSearch() -> Bool {
        let search = chrome.searchCollapses ? chrome.search as? WinUISearchFieldView : nil
        if search !== followedSearch {
            followedSearch?.leavesItsBar()
            followedSearch = search
            searchFold = BarSearchFold()
            search?.standsOnABar { [weak self] letsKeyboardGo in
                guard let self, let search = followedSearch else { return }
                if letsKeyboardGo || !stateui_winui_focused(search.handle) { searchFold.letKeyboardGo(holding: search.text) }
                apply(chrome)
            }
        }
        guard let search else { return false }
        return searchFold.standing(room: 0, least: 0, holdingWords: !search.text.isEmpty, collapses: true) == .folded
    }

    private var magnifier: WinUIToolbarAction {
        .search(isEnabled: followedSearch?.takesInput != false) { [weak self] in
            guard let self, let search = followedSearch else { return }
            searchFold.open()
            apply(chrome)
            _ = stateui_winui_focus(search.handle, true)
        }
    }

    /// A key went down in the window, before the element holding the focus has it: whether a view took it.
    func takesKey(key: Int32, modifiers: Int32) -> Bool {
        WinUIShortcuts.shortcut(key: key, modifiers: modifiers).map { chrome.takeKey?($0) == true } ?? false
    }

    /// The user pressed the way back (-1), the sidebar's toggle (-2), Escape (-3), or an action by its place.
    override func chose(_ index: Int) {
        switch index {
        case -1: if let sheet = chrome.sheet { sheet.back() } else { chrome.back?.perform() }
        case -2: chrome.sidebarToggle?()
        case -3: if chrome.escape?() != true { chrome.sheet?.dismiss() }
        default: if drawn.indices.contains(index), drawn[index].isEnabled { drawn[index].perform() }
        }
    }

    override func detach() {
        super.detach()
        followedSearch?.leavesItsBar()
        chrome = WinUIWindowChrome()
        actions = WinUIToolbarActions(bar: .titleBar)
    }
}
