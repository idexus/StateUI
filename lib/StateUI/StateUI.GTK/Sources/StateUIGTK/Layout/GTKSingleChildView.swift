// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A container of one child in its room: an overlay, a list's row - and a page (`GTKPageView`).
@MainActor
class GTKSingleChildView: GTKLayoutView {
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        SingleChildArithmetic.size(of: items.first, width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        guard let item = items.first, item.isShown else { return }

        item.view.layout(SingleChildArithmetic.place(of: item, in: bounds, direction: direction))
    }
}
