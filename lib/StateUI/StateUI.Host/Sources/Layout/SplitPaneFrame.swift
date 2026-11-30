// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a pane's native content stands inside the split that owns the panel.
@_spi(Host) public struct SplitPaneFrame {
    let slot: Rect
    let contentOffset: Point
    let documentOffset: Point

    /// The viewport in the split's document and the two native scroll offsets.
    public init(slot: Rect, contentOffset: Point, documentOffset: Point) {
        self.slot = slot
        self.contentOffset = contentOffset
        self.documentOffset = documentOffset
    }

    func place(_ local: Point) -> Point {
        Point(x: slot.x + local.x - contentOffset.x - documentOffset.x,
              y: slot.y + local.y - contentOffset.y - documentOffset.y)
    }
}

extension MountedElement {
    var paneFrame: SplitPaneFrame? { layoutParent?.splitPresentation?.viewportFrame?(mount) }

    /// Expresses a native pane's frame in its logical split, keeping window and page coordinates intact.
    public func frameInSplit(_ numbers: [Double]?) -> [Double]? {
        guard var numbers, numbers.count >= 4, let paneFrame else { return numbers }
        let point = paneFrame.place(Point(x: numbers[0], y: numbers[1]))
        numbers[0] = point.x
        numbers[1] = point.y
        return numbers
    }
}
