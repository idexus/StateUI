// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A page's bar at its foot (`.toolbar(.bottom)`): a row of WinUI's command bars beneath the page, its leading actions
/// at its start and the rest at its end, drawn as the title bar's are.
/// Design: docs/design/platforms/winui/pages.md#the-bar-at-the-foot
@MainActor
final class WinUIBottomToolbarView: WinUIView {
    /// The actions on the bar.
    private var actions = WinUIToolbarActions(bar: .foot)

    /// The actions as they were last drawn, in reading order, those behind "more" last.
    var drawn: [WinUIToolbarAction] { actions.drawn }

    /// Whether each action drawn stands behind "more", in the order of `drawn`.
    var drawnBehindMore: [Bool] { actions.drawnBehindMore }

    init() {
        super.init { number in stateui_winui_bottom_toolbar_make(number) }
    }

    /// Shows `chosen`, drawing only what changed.
    func show(_ chosen: ChromeActions) {
        let action = WinUIWindowController.action
        menuActions = actions.show(
            leading: BarPart.groups(of: chosen.start, leavingRoomOn: "WinUI's command bar").map { $0.map(action) }, trailing: BarPart.groups(of: chosen.end, leavingRoomOn: "WinUI's command bar").map { $0.map(action) },
            overflow: chosen.overflowSections.map { $0.map(action) }, on: handle)
        invalidateMeasure()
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
