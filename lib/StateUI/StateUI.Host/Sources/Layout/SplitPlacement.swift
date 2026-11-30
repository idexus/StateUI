// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The native frames from one arrangement of a split.
@_spi(Host) public struct SplitPlacement {
    /// Pane extents and divider ranges in reading order.
    public let allocation: SplitAllocation
    /// The child frames in source order, nil where a child is hidden.
    public let children: [Rect?]
    /// The slot frames in source order; a fixed slot can contain a larger child.
    public let slots: [Rect?]
    /// The divider frames, mirrored when the layout reads right to left.
    public let dividers: [Rect]
    /// The full scrollable size of the arrangement, including padding.
    public let extent: Size
}
