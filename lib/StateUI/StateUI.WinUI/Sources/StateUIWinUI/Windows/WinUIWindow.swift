// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A WinUI window: its title, its one chrome across the top, its menu bar and the row of tabs beneath it, and the
/// page shown in it, activated the first time it has one.
/// Design: docs/design/platforms/winui/pages.md#the-windows-chrome
@MainActor
final class WinUIWindow {
    /// The window, held until this is released.
    let handle: StateUIObjectRef

    /// The title last given; nil before the first.
    private var title: String??

    /// The view the window shows.
    private(set) var content: WinUIView?

    /// What the window lays over its page, under its sheets.
    private(set) var overlays: [WinUIView] = []

    /// The window's chrome, its menu bar, and the row a window's tabs stand in.
    let titleBar = WinUITitleBarView()
    let menuBar = WinUIMenuBarView()
    let tabRow = WinUITabsView()

    /// Whether the menu bar stands beneath the chrome: while the visible page has menus.
    private(set) var menuBarStands = false

    /// Where the row of tabs stands: across the window beneath its chrome, or across a sidebar view's detail.
    private(set) var tabsStandInWindow = false
    private(set) weak var tabsSplit: WinUISidebarView?

    private var activated = false

    /// Whether the window's scene hides it: while another scene is in front.
    private(set) var isHidden = false

    /// The number the window's own events name it by: its chrome's.
    var number: Int64 { titleBar.number }

    /// Whether the window was closed: what it tells after that is its closing's, and no one's to hear.
    private(set) var isClosed = false

    init() {
        handle = stateui_winui_window_make(titleBar.number)!
        stateui_winui_window_set_chrome(handle, titleBar.handle, nil, nil)
    }

    isolated deinit {
        stateui_winui_release(handle)
    }

    /// The window's name, which the system shows for it; nil for none.
    func setTitle(_ title: String?) {
        guard self.title != .some(title) else { return }
        self.title = .some(title)
        stateui_winui_window_set_title(handle, title ?? "")
    }

    /// Moves and sizes the window as `frame` asks, each request alone: a place from the corner of the screen's work
    /// area, a size the content's, in DIPs - one Windows' 32-bit pixels cannot hold not asked.
    /// Design: docs/design/platforms/winui/runtime.md#a-windows-frame
    func request(_ frame: WindowFrameRequest) {
        let requests = [frame.x, frame.y, frame.width, frame.height].map(pixels)
        stateui_winui_window_set_frame(handle, requests.map { $0 != nil }, requests.map { $0 ?? 0 })
    }

    /// Bounds the content's size as `limits` says; one it leaves unsaid, or Windows' pixels cannot hold, is WinUI's
    /// own.
    func bound(_ limits: WindowSizeLimits) {
        let limits = [limits.minimumWidth, limits.minimumHeight, limits.maximumWidth, limits.maximumHeight]
        stateui_winui_window_set_limits(handle, limits.map { $0.flatMap(pixels) ?? 0 })
    }

    /// `dips` in the window's whole pixels (`GeometryArithmetic.pixels`); nil where 32 bits cannot hold them.
    private func pixels(_ dips: Double?) -> Int32? {
        dips.flatMap { GeometryArithmetic.pixels($0, density: stateui_winui_window_scale(handle)) }
    }

    /// Makes the window what `traits` says: a button it leaves unsaid is WinUI's own, which lets the user press it;
    /// a blur or glass is the desktop acrylic at its thickness, its tint the window's color over it; none Mica. A
    /// background written shows behind the detail too.
    func apply(_ traits: WindowTraits) {
        stateui_winui_window_set_traits(
            handle, traits.isMaximizable ?? true, traits.isMinimizable ?? true, traits.floatsOnTop)
        let acrylic = traits.background.blur.map(Self.acrylic)
        // The acrylic's color: the blur's tint over the theme's, so the tint colors the acrylic itself - the
        // differ gives it again as the theme turns.
        let painted = traits.background.painted ?? traits.background.standIn
        let color = painted.flatMap { HostBrush($0).firstColor }?.argb ?? 0
        stateui_winui_window_set_backdrop(
            handle, acrylic != nil, acrylic?.thin ?? false, acrylic?.opacity ?? 0, acrylic?.tintOpacity ?? 0, color)
        let argb = traits.background.paint.flatMap { HostBrush($0).firstColor }.flatMap(\.argb)
        stateui_winui_window_set_background(handle, argb != nil, argb ?? 0)
        stateui_winui_window_clear_detail(handle, !traits.background.isEmpty)
    }

    /// The desktop acrylic a blur `thickness` thick is: the thin kind for the two thinnest, its luminosity hiding
    /// as much of the desktop as the blur does, and its tint in the theme's color from none on the thinnest to
    /// nine tenths on the thickest - the acrylic's luminosity alone barely tells the thicknesses apart.
    /// Design: docs/design/platforms/winui/runtime.md#a-windows-backdrop
    static func acrylic(_ thickness: Blur.Thickness) -> (thin: Bool, opacity: Float, tintOpacity: Float) {
        let opacity = thickness.opacity
        let thinnest = Blur.Thickness.ultraThin.opacity, thickest = Blur.Thickness.ultraThick.opacity
        let tint = 0.9 * (opacity - thinnest) / (thickest - thinnest)
        return (thickness.rawValue <= Blur.Thickness.thin.rawValue, Float(opacity), Float(tint))
    }

    /// Shows the window in `theme`, the system's for nil.
    func useTheme(_ theme: Theme?) {
        // The relay takes the theme's number, 0 for the system's.
        stateui_winui_window_set_theme(handle, theme?.rawValue ?? 0)
    }

    /// Shows `view` as the window's content - the first one activates the window, unless its scene hides it.
    func show(_ view: WinUIView?) {
        content = view
        stateui_winui_window_set_content(handle, view?.handle)
        activateFirstTime()
    }

    /// Hides the window as its scene goes behind another, or shows it again without activating it; one never shown
    /// is activated as it is first shown.
    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        isHidden = hidden
        if activated {
            stateui_winui_window_set_shown(handle, !hidden)
        } else {
            activateFirstTime()
        }
    }

    /// Activates the window the first time it has content and stands shown.
    private func activateFirstTime() {
        guard content != nil, !activated, !isHidden else { return }

        activated = true
        stateui_winui_window_activate(handle)
    }

    /// Shows `chrome`, its menus beneath it, and `tabs` - across the sidebar view's detail they stand in, or across the
    /// window.
    func apply(_ chrome: WinUIWindowChrome, tabs: WinUIWindowTabs?) {
        setTitle(chrome.title)
        titleBar.apply(chrome)
        menuBar.paint(background: chrome.background, foreground: chrome.foreground)
        menuBar.show(chrome.menuBar)
        if chrome.menuBar.isEmpty == menuBarStands {
            menuBarStands.toggle()
            standChrome()
        }
        if let tabs {
            tabRow.onSelectionChanged = tabs.select
            tabRow.show(tabs.tabs, selected: tabs.selected)
        }

        let inWindow = tabs != nil && tabs?.split == nil
        let split = tabs?.split
        guard inWindow != tabsStandInWindow || split !== tabsSplit else { return }

        // Out of where it stood before it stands anywhere else: an element has one parent.
        tabsSplit?.setDetailRow(nil)
        if tabsStandInWindow {
            tabsStandInWindow = false
            standChrome()
        }
        tabsSplit = split
        tabsStandInWindow = inWindow
        split?.setDetailRow(tabRow)
        if inWindow { standChrome() }
    }

    /// Stands the chrome across the window, and beneath it the menu bar and the tabs where they stand there.
    private func standChrome() {
        stateui_winui_window_set_chrome(
            handle, titleBar.handle, menuBarStands ? menuBar.handle : nil, tabsStandInWindow ? tabRow.handle : nil)
    }

    /// Shows `sheet` over everything the window shows, its sheets before included; it takes the keyboard.
    /// Design: docs/design/platforms/winui/pages.md#sheets
    func pushSheet(_ sheet: WinUISheetView) {
        stateui_winui_window_push_sheet(handle, sheet.handle)
    }

    /// Takes the top sheet away.
    func popSheet() {
        stateui_winui_window_pop_sheet(handle)
    }

    /// Lays `views` over the page, where it stands, and under its sheets, the first lowest - a click beside what they
    /// hold goes on to the page; none takes the layer away.
    /// Design: docs/design/platforms/winui/pages.md#the-windows-overlays
    func showOverlays(_ views: [WinUIView]) {
        overlays = views
        let handles: [StateUIObjectRef?] = views.map(\.handle)
        stateui_winui_window_set_overlays(handle, handles, Int32(handles.count))
    }

    /// Closes the window; one closed already stays as it is.
    func close() {
        guard !isClosed else { return }
        isClosed = true
        stateui_winui_window_close(handle)
    }

    /// The window closed of WinUI's accord - the user closed it: what it tells after that is no one's to hear.
    func closed() {
        isClosed = true
    }
}
