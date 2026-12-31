// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// WinUI's `ScrollViewer`, which a ScrollView stands over its whole room around the document it moves.
/// Design: docs/design/platforms/winui/layout.md#scrolling
@MainActor
final class WinUIScrollerView: WinUIView {
    /// Says where the view stands after it changed, in DIPs.
    var onScrolled: ((Point) -> Void)?

    /// Says the user took hold of the scroller, or let go of it.
    var onHeld: ((Bool) -> Void)?

    init() {
        super.init { number in stateui_winui_scroller_make(number) }
    }

    /// The document it moves, the ways it scrolls, and its bars.
    func set(
        content: WinUIView, orientations: Orientations, verticalBar: ScrollIndicatorVisibility,
        horizontalBar: ScrollIndicatorVisibility
    ) {
        stateui_winui_scroller_set(
            handle, content.handle, orientations.rawValue, verticalBar.rawValue, horizontalBar.rawValue)
    }

    /// Moves the view to `target` at once; the scroller says where it stands once it has moved.
    /// Whether a press where the content leaves the scroller empty goes through to what stands beneath; a wheel there
    /// then scrolls nothing.
    func letPressesThrough(_ through: Bool) {
        stateui_winui_scroller_let_through(handle, through)
    }

    func move(to target: Point) {
        stateui_winui_scroller_move(handle, target.x, target.y)
    }

    /// Where the view stands, and the farthest it reaches, in DIPs.
    var standing: (offset: Point, reach: Point) {
        var values = [0.0, 0.0, 0.0, 0.0]
        stateui_winui_scroller_offset(handle, &values)
        return (Point(x: values[0], y: values[1]), Point(x: values[2], y: values[3]))
    }

    override func held(_ holding: Bool) {
        onHeld?(holding)
    }

    override func detach() {
        super.detach()
        onScrolled = nil
        onHeld = nil
    }
}
