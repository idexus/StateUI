// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension ToolbarEdge {
    /// Whether anything of a page stands under its bar at this edge, so the bar shows its edge (`ScrollEdgeTreatment`)
    /// rather than stand on the page, the same on every host that draws it: nothing where the content stands clear of
    /// the room at this edge (`contentRunsUnder` false); where it runs under, its scroller's rows once they go on past
    /// the bar (`continues`), and anything else it holds always.
    /// Design: docs/design/host/layout.md#a-bar-at-the-top
    public func covers(contentRunsUnder: Bool, scroller: (offset: Point, reach: Point)?) -> Bool {
        guard contentRunsUnder else { return false }
        guard scroller != nil else { return true }
        return continues(scroller: scroller)
    }

    /// Whether a page's rows go on past its bar at this edge - under it, or beyond it where the bar stands beside the
    /// page: past the top once they scroll past their start, past the foot while they stand short of their end;
    /// none for no scroller.
    /// Design: docs/design/host/layout.md#a-bar-at-the-foot
    public func continues(scroller: (offset: Point, reach: Point)?) -> Bool {
        guard let scroller else { return false }
        return switch self {
        case .top: scroller.offset.y > 0.5
        case .bottom: scroller.offset.y < scroller.reach.y - 0.5
        }
    }
}
