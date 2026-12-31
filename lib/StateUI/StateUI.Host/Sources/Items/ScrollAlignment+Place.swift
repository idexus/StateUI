// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension ScrollAlignment {
    /// Where a scroller `side` long over `content`, `before` and `after` covered at its ends by the bars over it and
    /// standing at `now`, stands for an item from `start`, `length` long: the alignment's place in the room the bars
    /// leave, held within the scroller's reach; nil where the alignment is nearest and the item stands in view.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    @_spi(Host) public func offset(
        of start: Double, length: Double, side: Double, content: Double, before: Double, after: Double, at now: Double
    ) -> Double? {
        guard let place = place(of: start, length: length, in: side - before - after, at: now + before) else {
            return nil
        }
        return RangeArithmetic.clamped(place - before, lower: -before,
            upper: Swift.max(-before, content + after - side))
    }
}
