// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A sheet: a page a view presents, on a card over a veil across the window, under the head of the bar a stack in
/// it brings - its way back, the page's actions around its title, and its close button last.
/// Design: docs/design/platforms/winui/pages.md#sheets
@MainActor
final class WinUISheetView: WinUIView {
    /// What the head's way back and close button do; nil where the head shows none.
    private var back: (() -> Void)?
    private var close: (() -> Void)?

    /// The page's actions on the head.
    private var actions = WinUIToolbarActions(bar: .sheet)

    init() {
        super.init { number in stateui_winui_sheet_make(number) }
    }

    /// The search of the bar, on a line of its own under the head's title and actions.
    private lazy var search: WinUIHeadSearch = {
        let search = WinUIHeadSearch(on: self) { [weak self] box in
            if let self { stateui_winui_sheet_set_search(handle, box) }
        }
        search.showsAgain = { [weak self] in self?.showActions() }
        return search
    }()

    /// Shows the head's actions and its search as the search stands now.
    private var showActions: () -> Void = {}

    /// The room a card stands in, a dialog's (`SheetSizeArithmetic`): at least 320 x 184, 548 x 640 for a page asking
    /// none; at most the window less the card's 48 a side, which WinUI's layout holds it to.
    static let room = SheetRoom(
        least: Size(width: 320, height: 184), standard: Size(width: 548, height: 640),
        most: Size(width: 548, height: .infinity))

    /// Shows `page` under `title`, the way back where `back` is one, the page's actions at the head's edges and
    /// behind "more" (`leading`, `trailing`, `overflow`), and the close button where `close` is, each saying `words`,
    /// on a head standing on the bar's `material`, its words in `foreground`; as large as the page where it `fits`, at
    /// the standard size otherwise.
    func show(
        title: String, page: WinUIView?, back: (() -> Void)?, leading: [[WinUIToolbarAction]] = [],
        trailing: [[WinUIToolbarAction]] = [], overflow: [[WinUIToolbarAction]] = [], close: (() -> Void)?,
        search: (box: WinUISearchFieldView, collapses: Bool)? = nil,
        material: HostMaterial = HostMaterial(nil), foreground: MemberValue? = nil, words: ChromeWords, fits: Bool
    ) {
        self.back = back
        self.close = close
        let room = [Self.room.least.width, Self.room.least.height, Self.room.standard.width, Self.room.standard.height]
        stateui_winui_sheet_set(
            handle, title, page?.handle, back != nil, close != nil, words.back, words.close, fits, room)
        self.search.take(search?.box, collapses: search?.collapses == true)
        showActions = { [weak self] in
            guard let self else { return }
            let folded = self.search.isFolded ? [[self.search.magnifier]] : []
            actions.show(leading: leading, trailing: trailing + folded, overflow: overflow, on: handle)
            self.search.stand()
        }
        showActions()
        // Words on a band the tree paints: the color written, else light on a dark band and dark on a light one.
        let band = WinUIGround(material)
        let background = material.painted
        let written = BandTextColor.color(on: background, written: foreground)?.argb
        let theme: Theme? = background.flatMap(BandTextColor.light(on:)).map { $0 ? .dark : .light }
        let gradient = HostBrush(background).isGradient ? WinUIBrush(background) : .none
        gradient.withRelayBrush(over: Size(width: 0, height: 0)) { painted in
            stateui_winui_sheet_set_bar(
                handle, band.kind, band.argb, band.opacity, band.tintOpacity, painted, written != nil, written ?? 0,
                theme?.rawValue ?? 0)
        }
    }

    /// The ground the card stands on now.
    private var ground = WinUIGround(HostMaterial(nil))

    /// Stands the card on `ground` - its window's background: a color over the card's own, a blur as the in-app
    /// acrylic in its place; the card's own where it is empty.
    /// Design: docs/design/platforms/winui/pages.md#sheets
    func stand(on ground: HostMaterial) {
        let wanted = WinUIGround(ground)
        guard wanted != self.ground else { return }
        self.ground = wanted
        stateui_winui_sheet_set_ground(handle, wanted.kind, wanted.argb, wanted.opacity, wanted.tintOpacity)
    }

    /// What the sheet lays over its page.
    private(set) var overlays: [WinUIView] = []

    /// Lays `views` over the page, on the card, the first lowest - a click beside what they hold goes on to the page;
    /// none takes the layer away.
    /// Design: docs/design/platforms/winui/pages.md#the-windows-overlays
    func showOverlays(_ views: [WinUIView]) {
        guard views.map(ObjectIdentifier.init) != overlays.map(ObjectIdentifier.init) else { return }
        overlays = views
        let handles: [StateUIObjectRef?] = views.map(\.handle)
        stateui_winui_sheet_set_overlays(handle, handles, Int32(handles.count))
    }

    /// The actions on the head as they were last drawn, in reading order, those behind "more" last.
    var drawn: [WinUIToolbarAction] { actions.drawn }

    /// Lets go of the page it shows and what it lays over it: the page may stand on a sheet of its own before this one
    /// goes, and an element stands in one parent.
    func letGoOfItsPage() {
        search.letGoOfSearch()
        stateui_winui_sheet_let_go(handle)
        showOverlays([])
    }

    /// The user pressed the way back (-1), the close button (-2), or an action by its place.
    override func chose(_ index: Int) {
        switch index {
        case -1: back?()
        case -2: close?()
        default: if drawn.indices.contains(index), drawn[index].isEnabled { drawn[index].perform() }
        }
    }
}
