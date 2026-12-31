// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A pane's child in its own scrollable document when the child overflows the slot.
@_spi(Host) public struct SplitPanePlacement {
    /// The moving viewport of a pane in the split's document. A smaller child keeps its aligned position.
    public static func viewport(in slot: Rect, showing child: Rect) -> Rect {
        let left = max(slot.x, child.x), top = max(slot.y, child.y)
        return Rect(x: left, y: top, width: max(0, min(slot.x + slot.width, child.x + child.width) - left),
                    height: max(0, min(slot.y + slot.height, child.y + child.height) - top))
    }
    /// The child's frame relative to the scrollable document.
    public let content: Rect
    /// The union of the assigned slot and the child's actual bounds.
    public let extent: Size
    /// The initial scroll offset that keeps the child's aligned edge in place, including a right-to-left overflow.
    public let offset: Point
    /// Whether the native pane needs scrolling to reveal all its content.
    public let overflows: Bool

    /// Converts the slot and child from the split's physical coordinates into local document coordinates.
    public init(slot: Rect, child: Rect) {
        let x = min(slot.x, child.x), y = min(slot.y, child.y)
        content = Rect(x: child.x - x, y: child.y - y, width: child.width, height: child.height)
        extent = Size(width: max(slot.x + slot.width, child.x + child.width) - x,
                      height: max(slot.y + slot.height, child.y + child.height) - y)
        offset = Point(x: slot.x - x, y: slot.y - y)
        overflows = extent.width > slot.width || extent.height > slot.height
    }

    /// Where a pane scrolled to `standing` goes once its aligned offset moves from `previous` to this placement's:
    /// the user's position, moved by the change, which the toolkit keeps within its document; this placement's
    /// offset where nothing was aligned before.
    /// Design: docs/design/host/layout.md#resizable-splits
    public func offset(following standing: Point, from previous: Point?) -> Point {
        guard let previous else { return offset }
        return Point(x: standing.x + offset.x - previous.x, y: standing.y + offset.y - previous.y)
    }
}
