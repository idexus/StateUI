// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A Toolbar standing in content: a panel of StateUI's own holding the row of command bars a page's foot stands.
/// The panel is the view - met by assistive technology, shown, enabled and given a background as any layout is -
/// and the row wears the bar's look over it.
/// Design: docs/design/platforms/winui/pages.md#a-toolbar-standing-in-content
@MainActor
final class WinUIToolbarView: WinUILayoutView {
    /// The bar it shows.
    let bar = WinUIBottomToolbarView()

    override init() {
        super.init()
        holdChildren()
    }

    /// Shows `actions`, by a bar's rules.
    func show(_ actions: ChromeActions) {
        bar.show(actions)
        invalidateMeasurements()
    }

    override func heldViews() -> [WinUIView] {
        super.heldViews() + [bar]
    }

    /// The row places its actions itself, so it takes the toolbar's direction - its leading actions at the
    /// reading's start; this panel stands left to right.
    /// Design: docs/design/platforms/winui/layout.md#right-to-left
    override func setDirection(_ direction: LayoutDirection) {
        super.setDirection(direction)
        bar.setDirection(direction)
    }

    override var directionHolder: WinUIView? { bar }

    /// What it asks of its layout (`ToolbarRoom`): the width offered by the row's own height, what its actions ask
    /// where none is offered. Holding nothing it is hidden by the host layer's rule, and asked nothing.
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        if let width, !Self.inArrangement { bar.fit(width: width) }
        return ToolbarRoom.size(offered: width, natural: bar.measured(width: nil))
    }

    override func arrange(in bounds: Rect) {
        bar.layout(bounds)
    }

    override func detach() {
        super.detach()
        bar.detach()
    }
}
