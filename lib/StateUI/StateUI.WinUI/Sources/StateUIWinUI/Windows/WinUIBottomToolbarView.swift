// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A page's bar at its foot (`.toolbar(.bottom)`): a row of WinUI's command bars beneath the page, its leading actions
/// at its start and the rest at its end, drawn as the title bar's are. A toolbar standing in content holds one and
/// gives it a bar's look (`WinUIToolbarView`).
/// Design: docs/design/platforms/winui/pages.md#the-bar-at-the-foot
@MainActor
final class WinUIBottomToolbarView: WinUIView {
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

    /// Shows `chosen`, drawing only what changed.
    func show(_ chosen: ChromeActions) {
        let action = WinUIWindowController.action
        menuActions = actions.show(
            leading: BarPart.groups(of: chosen.start, leavingRoomOn: "WinUI's command bar").map { $0.map(action) }, trailing: BarPart.groups(of: chosen.end, leavingRoomOn: "WinUI's command bar").map { $0.map(action) },
            overflow: chosen.overflowSections.map { $0.map(action) }, on: handle)
        // Actions drawn anew take the words' color the bar wears.
        if look.background != nil || look.foreground != nil { dress() }
        invalidateMeasure()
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
        actions = WinUIToolbarActions(bar: .foot)
    }
}
