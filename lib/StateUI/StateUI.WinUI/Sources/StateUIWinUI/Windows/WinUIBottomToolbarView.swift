// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A page's bar at its foot (`.toolbar(.bottom)`): a row of WinUI's command bars beneath the page, its leading actions
/// at its start and the rest at its end, drawn as the title bar's are. A toolbar standing in content holds one and
/// gives it a bar's look (`WinUIToolbarView`). Its search is a box in the room between its command bars, or the
/// magnifier it folds into (`BarSearchFold`), which opens the box across the row.
/// Design: docs/design/platforms/winui/pages.md#the-bar-at-the-foot
@MainActor
final class WinUIBottomToolbarView: WinUIView, SearchHolding {
    /// The actions on the bar.
    private var actions = WinUIToolbarActions(bar: .foot)

    /// The bar's look it was last given; a page's foot is given none.
    private var look: (background: MemberValue?, foreground: MemberValue?) = (nil, nil)

    /// The actions as they were last drawn, in reading order, those behind "more" last.
    var drawn: [WinUIToolbarAction] { actions.drawn }

    /// Whether each action drawn stands behind "more", in the order of `drawn`.
    var drawnBehindMore: [Bool] { actions.drawnBehindMore }

    /// A row of command bars lays its actions out itself, in the direction it is given.
    override var takesDirection: Bool { true }

    init() {
        super.init { number in stateui_winui_bottom_toolbar_make(number) }
    }

    /// What the bar shows, and its search: its box, and whether it always collapses.
    private var shown = ChromeActions()
    private(set) var search: WinUISearchFieldView?
    private var collapses = false

    private var fold = BarSearchFold()

    /// How its search stands.
    private(set) var standing = BarSearchFold.Standing.field

    /// The width the row was last given, and how wide it asks to stand with its search folded; nil for not read since
    /// its actions changed.
    private var width: Double?
    private var foldedWidth: Double?

    /// The narrowest the search stands as a box, and how wide its magnifier stands, a command bar's own button.
    static let leastSearch = 160.0
    static let magnifier = 40.0

    /// Shows `chosen`, drawing only what changed.
    func show(_ chosen: ChromeActions) {
        shown = chosen
        foldedWidth = nil
        let box = chosen.search?.winUI.view as? WinUISearchFieldView
        if box !== search {
            search?.leaves(self)
            search?.leavesItsBar()
            box?.stands(on: self)
            search = box
            fold = BarSearchFold()
            box?.standsOnABar { [weak self] letsKeyboardGo in self?.searchChanged(letsKeyboardGo) }
        }
        collapses = chosen.search?.alwaysCollapses == true
        standSearch()
        invalidateMeasure()
    }

    /// Lets its field go as another bar takes the search, holding none; what it draws around it is drawn again next time.
    /// Design: docs/design/host/pages.md#a-bars-search
    func letGoOfSearch() {
        search?.leavesItsBar()
        search = nil
        stateui_winui_bottom_toolbar_set_search(handle, nil)
    }

    private func draw() {
        showActions(standing)
        stateui_winui_bottom_toolbar_set_search(handle, standing == .folded ? nil : search?.handle)
        // Actions drawn anew take the words' color the bar wears.
        if look.background != nil || look.foreground != nil { dress() }
    }

    /// Draws the row's actions around a search standing as `standing`: those written before a box before it, those
    /// after it after; around a magnifier all at the end; none beside a box opened across the row.
    private func showActions(_ standing: BarSearchFold.Standing) {
        let action = WinUIWindowController.action
        let groups = { (parts: [BarPart]) in
            BarPart.groups(of: parts, leavingRoomOn: "WinUI's command bar").map { $0.map(action) }
        }
        let (start, end) = (groups(shown.start), groups(shown.end))
        let overflow = shown.overflowSections.map { $0.map(action) }
        let (before, after) = (Array(end.prefix(shown.groupsBeforeSearch)), Array(end.dropFirst(shown.groupsBeforeSearch)))
        if search == nil {
            actions.show(leading: start, trailing: end, overflow: overflow, on: handle)
        } else {
            switch standing {
            case .field: actions.show(leading: start + before, trailing: after, overflow: overflow, on: handle)
            case .folded:
                actions.show(leading: start, trailing: before + [[searchButton]] + after, overflow: overflow, on: handle)
            case .opened: actions.show(leading: [], trailing: [], overflow: [], on: handle)
            }
        }
    }

    /// The magnifier the search folds into, a command of the row's as any.
    private var searchButton: WinUIToolbarAction {
        .search(isEnabled: search?.takesInput != false) { [weak self] in
            guard let self else { return }
            fold.open()
            standSearch()
            measureAgain()
            // A box just stood is in no window until WinUI lays the row out, and refuses the keyboard till then.
            stateui_winui_update_layout(handle)
            if let search { _ = stateui_winui_focus(search.handle, true) }
        }
    }

    /// Stands the search in the room a row `width` wide leaves it; asked as the row is measured.
    func fit(width: Double) {
        guard search != nil, width != self.width else { return }
        self.width = width
        standSearch()
    }

    /// Stands the search as the row's room says, and the row's actions around it.
    private func standSearch() {
        if let search, let width {
            if foldedWidth == nil {
                // The command bars alone: a box taken out to measure the row would let the keyboard go.
                showActions(.folded)
                foldedWidth = stateui_winui_bottom_toolbar_actions_width(handle)
            }
            standing = fold.standing(
                room: width - (foldedWidth ?? 0) + Self.magnifier, least: Self.leastSearch,
                holdingWords: !search.text.isEmpty, collapses: collapses)
        }
        draw()
    }

    /// The search let the keyboard go, or the program wrote its words.
    private func searchChanged(_ letsKeyboardGo: Bool) {
        guard let search else { return }
        if letsKeyboardGo || !stateui_winui_focused(search.handle) { fold.letKeyboardGo(holding: search.text) }
        let before = standing
        standSearch()
        if standing != before { measureAgain() }
    }

    /// Wears a bar's look: its ground - a color, the in-app acrylic for a blur, a gradient over its box - and its
    /// actions' words in the color written, else light on a dark ground and dark on a light one (`BandTextColor`);
    /// WinUI's own where nil.
    /// Design: docs/design/platforms/winui/pages.md#a-toolbar-standing-in-content
    func wear(background: MemberValue?, foreground: MemberValue?) {
        look = (background, foreground)
        dress()
    }

    /// Paints the look the bar wears, a gradient at each size the bar takes.
    private func dress() {
        // The bar's material: a color, or the in-app acrylic for a blur - whose paint its words are read against.
        let material = HostMaterial(look.background)
        let (ground, painted) = (WinUIGround(material), material.painted)
        let words = BandTextColor.color(on: painted, written: look.foreground)?.argb
        let theme: Theme? = painted.flatMap(BandTextColor.light(on:)).map { $0 ? .dark : .light }
        let gradient = HostBrush(painted).isGradient ? WinUIBrush(painted) : .none
        paint(.background, followsSize: gradient.followsSize) { [weak self] size in
            guard let handle = self?.handle else { return }
            gradient.withRelayBrush(over: size) { brush in
                stateui_winui_bottom_toolbar_set_look(
                    handle, ground.kind, ground.argb, ground.opacity, ground.tintOpacity, brush, words != nil,
                    words ?? 0, theme?.rawValue ?? 0)
            }
        }
    }

    /// The user pressed an action, by its place.
    override func chose(_ index: Int) {
        if drawn.indices.contains(index), drawn[index].isEnabled { drawn[index].perform() }
    }

    override func detach() {
        super.detach()
        search?.leaves(self)
        search?.leavesItsBar()
        search = nil
        actions = WinUIToolbarActions(bar: .foot)
    }
}
