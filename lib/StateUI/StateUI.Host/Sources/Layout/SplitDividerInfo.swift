// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The physical divider and the effective range of its adjustable native control.
@_spi(Host) public struct SplitDividerInfo: Equatable, Sendable {
    /// The axis of the line itself.
    public let orientation: Orientation
    /// Where the semantic separator accepts input in the split's coordinates.
    public let hit: Rect
    /// The visible slot, in local coordinates of the wider hit target.
    public let decoration: Rect
    /// The current length of the pane before the divider.
    public let value: Double
    /// The least reachable length of that pane.
    public let minimum: Double
    /// The greatest reachable length of that pane.
    public let maximum: Double
    /// Whether either neighbor can give the other some room.
    public var isAdjustable: Bool { maximum > minimum }

    let index: Int
    /// The workspace branch the divider adjusts; nil in a split view.
    let branch: SplitNodeID?
    /// The axis along which the divider's neighbors stand.
    var axis: Orientation { orientation == .vertical ? .horizontal : .vertical }

    init(slot: Rect, axis: Orientation, index: Int, lengths: [Double], range: ClosedRange<Double>, branch: SplitNodeID? = nil) {
        self.index = index
        self.branch = branch
        orientation = axis == .horizontal ? .vertical : .horizontal
        value = lengths[index]
        minimum = value + range.lowerBound
        maximum = value + range.upperBound
        let thickness = axis == .horizontal ? slot.width : slot.height
        let extra = min(max(0, (20 - thickness) / 2), min(lengths[index], lengths[index + 1]) / 2)
        var target = slot
        if axis == .horizontal { target.x -= extra; target.width += 2 * extra }
        else { target.y -= extra; target.height += 2 * extra }
        hit = target
        decoration = Rect(x: slot.x - target.x, y: slot.y - target.y, width: slot.width, height: slot.height)
    }

    /// A native rule centered in the visible slot, clipped to its thickness.
    public func line(thickness: Double) -> Rect {
        var result = decoration
        if orientation == .vertical {
            result.width = min(result.width, max(0, thickness))
            result.x += (decoration.width - result.width) / 2
        } else {
            result.height = min(result.height, max(0, thickness))
            result.y += (decoration.height - result.height) / 2
        }
        return result
    }
}

extension MountedElement {
    /// The active boundary for this divider; nil when it has no visible neighbor.
    public var splitDividerInfo: SplitDividerInfo? {
        type == SplitDividerContract.nodeType ? parent?.splitPresentation?.dividers[id] : nil
    }

    /// Sets the preceding pane's length through the same adjustment as dragging or using an arrow key.
    public func setSplitDividerValue(_ value: Double, in runtime: HostRuntime) {
        guard lifecycle == .active, isTarget, let info = splitDividerInfo else { return }
        parent?.splitPresentation?.step(self, by: value - info.value, in: runtime)
    }
}
