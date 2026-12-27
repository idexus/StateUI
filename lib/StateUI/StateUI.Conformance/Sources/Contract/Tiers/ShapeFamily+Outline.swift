// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// How a shape's outline is drawn, read off what the host draws: its dashes, where they start, and its ends - each
/// case made for every shape.
/// Design: docs/design/host/conformance.md#a-drawing-read-by-its-colors
extension ShapeFamily {
    /// The outline cases.
    @MainActor
    static func outlineCases(_ element: String) -> [ConformanceCase] {
        [dashed(element), dashShifted(element), capped(element)]
    }

    /// A dashed outline leaves gaps along its run, which a solid one does not.
    @MainActor
    static func dashed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isDashedAsTheTreeSays", proves: [
            VerdictSubject(ShapeContract.dash, on: element),
        ]) { s in
            s.start {
                VStack {
                    Specimens.view(element, outlined(element, width: 4) + [Write(ShapeContract.dash, [1.0, 1.0])])
                }
            }
            let shape = try s.specimen(element)
            let run = try Self.run(along: element, width: 4, on: shape, in: s)
            s.expect(run.contains(true) && run.contains(false), true, "dashes and gaps along its outline")
        }
    }

    /// The dashes start as far along the pattern as their phase says: shifted by one dash, they stand where the gaps
    /// stood.
    @MainActor
    static func dashShifted(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).startsItsDashesWhereThePhaseSays", proves: [
            VerdictSubject(ShapeContract.dashPhase, on: element),
        ], needs: [VerdictSubject(ShapeContract.dash, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shifted = State(wrappedValue: false)
            s.start {
                Specimens.page(element, outlined(element, width: 4) + [
                    Write(ShapeContract.dash, [2.0, 2.0]),
                    Write(ShapeContract.dashPhase, shifted.wrappedValue ? 2.0 : 0),
                ], beside: [Button("Shift") { shifted.wrappedValue = true }.id("change")])
            }
            let shape = try s.specimen(element)
            let first = try Self.run(along: element, width: 4, on: shape, in: s)

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try Self.run(along: element, width: 4, on: shape, in: s) != first }
            s.expect(try Self.run(along: element, width: 4, on: shape, in: s) != first, true, "the dashes moved along")
        }
    }

    /// Short dashes - dashes and gaps are measured in the outline's widths - take more of the outline with squared
    /// ends than with flat ones: each end reaches half the line's width past where the dash stops.
    @MainActor
    static func capped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).endsItsLinesAsTheTreeSays", proves: [
            VerdictSubject(ShapeContract.lineCap, on: element),
        ], needs: [VerdictSubject(ShapeContract.dash, on: element), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let squared = State(wrappedValue: false)
            s.start {
                Specimens.page(element, outlined(element, width: 4) + [
                    Write(ShapeContract.dash, [0.5, 3.5]),
                    Write(ShapeContract.lineCap, squared.wrappedValue ? LineCap.square : .flat),
                ], beside: [Button("Square") { squared.wrappedValue = true }.id("change")])
            }
            let shape = try s.specimen(element)
            let flat = try Self.run(along: element, width: 4, on: shape, in: s).filter { $0 }.count

            try s.perform(.activate, on: s.element("change"))
            let square = { try Self.run(along: element, width: 4, on: shape, in: s).filter { $0 }.count }
            try s.settle { try square() >= flat + 3 }
            s.expect(try square() >= flat + 3, true, "squared ends reach past each dash")
        }
    }

    /// `element` outlined in red, `width` wide, filled with nothing, 40 by 40, a figure with a corner set in from its
    /// room where it has points of its own.
    @MainActor
    static func outlined(_ element: String, width: Double) -> [any Worn] {
        inset(element) + [
            Write(ShapeContract.stroke, Brush.solidColor(.red)), Write(ShapeContract.lineWidth, width),
            Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
        ]
    }

    /// A figure of points set eight in from the room, so its corners' outer side stands inside it.
    @MainActor
    static func inset(_ element: String) -> [any Worn] {
        let square = [Point(x: 8, y: 8), Point(x: 32, y: 8), Point(x: 32, y: 32), Point(x: 8, y: 32)]
        let atItsSize = Write(ContentModeElementContract.contentMode, ContentMode.center)
        return switch element {
        case "Line": [
            Write(LineContract.from, Point(x: 0, y: 20)),
            Write(LineContract.to, Point(x: 40, y: 20)),
        ]
        case "Polygon": [Write(PointsShapeContract.points, square), atItsSize]
        case "Polyline": [Write(PointsShapeContract.points, square + [Point(x: 8, y: 8)]), atItsSize]
        case "Path": [Write(PathContract.geometry, PathGeometry(from: Point(x: 8, y: 8)) { path in
            path.line(to: Point(x: 32, y: 8))
            path.line(to: Point(x: 32, y: 32))
            path.line(to: Point(x: 8, y: 32))
            path.close()
        }), atItsSize]
        default: []
        }
    }

    /// Whether the outline is drawn at each of a run of points along it, `width` wide: a line's middle, a
    /// rectangle's top edge, an ellipse's top, a figure's top side.
    @MainActor
    static func run(along element: String, width: Double, on shape: MountedElement, in s: CaseHarness) throws -> [Bool] {
        try s.shows(.red, on: shape, at: points(along: element, width: width))
    }

    /// The points along `element`'s outline the run is read at.
    static func points(along element: String, width: Double) -> [Point] {
        switch element {
        case "Line": return (2...38).map { Point(x: Double($0), y: 20) }
        case "Rectangle": return (Int(width) + 2...38 - Int(width)).map { Point(x: Double($0), y: width / 2) }
        case "Ellipse", "Capsule":
            let radius = 20 - width / 2
            return (8...32).map { x in
                let across = Double(x) - 20
                return Point(x: Double(x), y: 20 - (radius * radius - across * across).squareRoot())
            }
        default: return (10...30).map { Point(x: Double($0), y: 8) }
        }
    }
}
