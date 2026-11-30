// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page, or a container like it: its one child in its room.
@MainActor
class GTKSingleChildView: GTKLayoutView {
    /// The edge a page's bottom view shows while rows go on past it, as its frame stands it; nil for no bar.
    var bottomViewEdge: ScrollEdgeTreatment?

    /// The edge the header bar over a page shows while rows go on past its foot, as its frame stands it.
    var barScrollEdge: ScrollEdgeTreatment?

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        SingleChildArithmetic.size(of: items.first, width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        guard let item = items.first, item.isShown else { return }

        item.view.layout(SingleChildArithmetic.place(of: item, in: bounds, direction: direction))
    }
}
