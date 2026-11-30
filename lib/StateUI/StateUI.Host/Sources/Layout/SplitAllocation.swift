// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The occupied intervals of a split in reading order, before mirroring into physical coordinates.
@_spi(Host) public struct SplitAllocation: Equatable, Sendable {
    /// The axis along which the panes stand.
    public let orientation: Orientation
    /// Identity of the visible panes in order.
    public var ids: [ElementID] { slots.map(\.id) }
    /// The extent assigned to each visible pane.
    public let lengths: [Double]
    /// Start of each visible pane.
    public let origins: [Double]
    /// Start of the divider between each consecutive pair.
    public let dividerOrigins: [Double]
    /// Space occupied by panes and dividers, including any overflow past the available extent.
    public let extent: Double
    /// Space remaining after the last visible pane.
    public let slack: Double

    let slots: [SplitSlot]
    var generation = 0

    init(orientation: Orientation, slots: [SplitSlot], lengths: [Double], divider: Double, available: Double?) {
        self.orientation = orientation
        self.slots = slots
        self.lengths = lengths
        var starts: [Double] = [], boundaries: [Double] = []
        var cursor = 0.0
        for (index, length) in lengths.enumerated() {
            if index > 0 {
                boundaries.append(cursor)
                cursor += divider
            }
            starts.append(cursor)
            cursor += length
        }
        origins = starts
        dividerOrigins = boundaries
        extent = cursor
        slack = max(0, (available ?? cursor) - cursor)
    }

    /// The allowed logical movement between the panes at `index` and `index + 1`, nil for no such divider.
    public func deltaRange(at index: Int) -> ClosedRange<Double>? {
        guard dividerOrigins.indices.contains(index) else { return nil }
        let a = slots[index], b = slots[index + 1]
        let low = max(a.lower - lengths[index], lengths[index + 1] - b.upper)
        let high = min(a.upper - lengths[index], lengths[index + 1] - b.lower)
        return min(0, low)...max(0, high)
    }

    /// A physical delta expressed in the split's reading direction.
    public func logicalDelta(_ physical: Double, direction: LayoutDirection) -> Double {
        orientation == .horizontal && direction == .rightToLeft ? -physical : physical
    }
}
