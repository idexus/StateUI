// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A driver's press on a view that carries a value, as its toolkit's own drag tells it: where the pointer stands in the window, the
/// points of its acts counted from where the view was drawn as the press went down.
@_spi(Host) public struct ValuePress {
    private var corner = Point.zero

    /// Makes a press that has not gone down.
    public init() {}

    /// What the view hears of `act`; nil for an act that is no part of a press.
    @MainActor
    public mutating func heard(_ act: DriverAction, on element: MountedElement) -> HeardInput? {
        switch act {
        case .pressDown(let point):
            corner = element.drawnFrame.map { Point(x: $0.x, y: $0.y) } ?? .zero
            return .valueDragged(.began, at: inWindow(point))
        case .drag(let point): return .valueDragged(.changed, at: inWindow(point))
        case .lift(let point): return .valueDragged(.ended, at: inWindow(point))
        case .cancelPress: return .valueDragged(.cancelled, at: nil)
        default: return nil
        }
    }

    private func inWindow(_ point: Point) -> Point { Point(x: corner.x + point.x, y: corner.y + point.y) }
}
