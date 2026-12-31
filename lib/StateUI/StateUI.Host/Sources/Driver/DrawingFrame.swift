// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The drawable extent in the same coordinates as the sample points.
/// Design: docs/design/host/conformance.md#a-color-drawn
@_spi(Host) public struct DrawingFrame {
    private let width: Double
    private let height: Double

    /// The current native extent, before rounding to a bitmap size.
    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// Every Canvas sample needs an actual pixel. Other elements can be queried beyond their edges.
    public func covers(_ points: [Point], of type: NodeType) -> Bool {
        type != CanvasContract.nodeType || points.allSatisfy(contains)
    }

    private func contains(_ point: Point) -> Bool {
        point.x >= 0 && point.y >= 0 && point.x < width && point.y < height
    }

    /// Reads a tightly packed premultiplied RGBA bitmap at one pixel per point.
    /// A missing sample leaves the frame pending. A transparent pixel supplies a nil color.
    public func colors(of type: NodeType, at points: [Point], rgba: UnsafeRawBufferPointer) -> [Color?]? {
        guard covers(points, of: type) else { return nil }
        let stride = Int(width.rounded(.up)) * 4
        guard rgba.count >= stride * Int(height.rounded(.up)) else { return nil }
        return points.map { point -> Color? in
            guard contains(point) else { return nil }
            let offset = Int(point.y) * stride + Int(point.x) * 4
            let alpha = Int(rgba[offset + 3])
            guard alpha > 127 else { return nil }
            func channel(_ index: Int) -> Int { min(255, Int(rgba[offset + index]) * 255 / alpha) }
            return Color(red: channel(0), green: channel(1), blue: channel(2))
        }
    }
}
