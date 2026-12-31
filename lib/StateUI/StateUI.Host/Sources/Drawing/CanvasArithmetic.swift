// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

import StateUIFoundation

/// The canvas's arcs as curves, the same on every host drawing in Swift.
/// Design: docs/design/types/drawing.md#settings-hold-until-changed
@_spi(Host) public enum CanvasArithmetic {
    /// The arc of the ellipse filling `rect` from `start` to `end` degrees - clockwise or not, a turn past the whole
    /// the ellipse whole - as curves: a wedge from the middle, or closed across, or open.
    public static func arc(
        in rect: Rect, start: Double, end: Double, clockwise: Bool, closed: Bool, wedge: Bool
    ) -> [HostArclessCommand] {
        guard start.isFinite, end.isFinite else { return [] }
        let middle = Point(x: rect.x + rect.width / 2, y: rect.y + rect.height / 2)
        let (radiusX, radiusY) = (abs(rect.width) / 2, abs(rect.height) / 2)
        // The turn in degrees, reduced to one whatever the angles' size: the way asked, or whole past a whole.
        let whole = abs(end - start) >= 360
        var turn = (end - start).truncatingRemainder(dividingBy: 360)
        if clockwise, turn < 0 { turn += 360 }
        if !clockwise, turn > 0 { turn -= 360 }
        if whole { turn = clockwise ? 360 : -360 }
        let from = start.truncatingRemainder(dividingBy: 360) * .pi / 180
        let to = from + turn * .pi / 180
        func point(_ angle: Double) -> Point {
            Point(x: middle.x + radiusX * cos(angle), y: middle.y + radiusY * sin(angle))
        }

        // An arc of a whole turn begins where it ends: it runs as two halves.
        let halfway = (from + to) / 2
        let steps = whole ? [(from, halfway), (halfway, to)] : [(from, to)]
        var commands: [HostArclessCommand] = wedge ? [.move(middle), .line(point(from))] : [.move(point(from))]
        for (a, b) in steps {
            commands += PathGeometry.arc(
                from: point(a), to: point(b), radiusX: radiusX, radiusY: radiusY, rotation: 0,
                largeArc: abs(b - a) > .pi, sweep: clockwise)
        }
        if closed || wedge { commands.append(.close) }
        return commands
    }
}
