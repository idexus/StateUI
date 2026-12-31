// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ShapeContract` on a host: a shape is outlined as the tree says, and every way its outline is drawn - its width,
/// dashes, ends - its placement in its room and its transform held as the tree gives them; each case made for every
/// shape.
@_spi(Host) public enum ShapeFamily: ConformanceFamily {
    public static let name = "Shape"

    public static var cases: [ConformanceCase] { written.proving(ShapeContract.self) }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        Specimens.wearing(ShapeContract.self).flatMap { element in
            [
                outlined(element), placedByItsAspect(element), movedByItsTransform(element),
                MemberCases.holds(ShapeContract.stroke, on: element, .solidColor(.red), then: .solidColor(.blue), with: figure(element)),
                MemberCases.holds(
                    ShapeContract.lineWidth, on: element, 2, then: 6,
                    with: figure(element) + [Write(ShapeContract.stroke, Brush.solidColor(.red))]),
                MemberCases.holds(ShapeContract.dash, on: element, [3, 2], then: [1, 1], with: stroked(element)),
                MemberCases.holds(ShapeContract.dashPhase, on: element, 0, then: 2.5, with: stroked(element)),
                MemberCases.holds(ShapeContract.lineCap, on: element, .flat, then: .round, with: stroked(element)),
                MemberCases.holds(ContentModeElementContract.contentMode, on: element, .fit, then: .stretch, with: figure(element)),
                MemberCases.holds(ShapeContract.geometryTransform, on: element, .identity, then: .rotate(45), with: figure(element)),
            ] + outlineCases(element)
        }
    }

    /// A shape's outline is drawn in its color, as wide as the tree says.
    @MainActor
    static func outlined(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isOutlinedInItsColorAndWidth", proves: [
            VerdictSubject(ShapeContract.stroke, on: element), VerdictSubject(ShapeContract.lineWidth, on: element),
        ]) { s in
            s.start {
                Specimens.page(element, figure(element) + [
                    Write(ShapeContract.stroke, Brush.solidColor(.red)), Write(ShapeContract.lineWidth, 8),
                    Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                ])
            }
            let shape = try s.specimen(element)
            let edge = Self.onOutline(element)
            try s.settle { try s.shows(.red, on: shape, at: edge) }
            s.expect(try s.color(of: shape, at: edge), shows: .red, "on its outline")
        }
    }

    /// A figure drawn in its own small numbers is fitted whole into its room, keeping its proportions, or stretched
    /// across it as its aspect says; a rectangle and an ellipse fill their room either way.
    @MainActor
    static func placedByItsAspect(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isPlacedInItsRoomAsItsAspectSays", proves: [
            VerdictSubject(ContentModeElementContract.contentMode, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let stretched = State(wrappedValue: false)
            let paint: [any Worn] = element == "Line" || element == "Polyline"
                ? [Write(ShapeContract.stroke, Brush.solidColor(.red)), Write(ShapeContract.lineWidth, 4)]
                : [Write(FilledShapeContract.fill, Material.color(.red))]
            s.start {
                Specimens.page(element, small(element) + paint + [
                    Write(ContentModeElementContract.contentMode, stretched.wrappedValue ? ContentMode.stretch : .fit),
                    Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                    Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
                ], beside: [Button("Stretch") { stretched.wrappedValue = true }.id("change")])
            }
            let shape = try s.specimen(element)
            let stroked = element == "Line" || element == "Polyline"
            let probe = stroked ? Point(x: 70, y: 35) : Point(x: 75, y: 5)
            let fills = element == "Rectangle" || element == "Ellipse" || element == "Capsule"
            let inside = stroked || fills ? Point(x: 40, y: 20) : Point(x: 55, y: 5)
            try s.settle { try s.shows(.red, on: shape, at: inside) }
            if fills {
                s.expect(try s.color(of: shape, at: Point(x: 40, y: 20)), shows: .red, "filling its room")
            } else {
                s.expect(try s.color(of: shape, at: probe), nil, "fitted, its proportions kept")
            }

            try s.perform(.activate, on: s.element("change"))
            let across = fills ? Point(x: 40, y: 20) : probe
            try s.settle { try s.shows(.red, on: shape, at: across) }
            s.expect(try s.color(of: shape, at: across), shows: .red, "stretched across its room")
        }
    }

    /// A shape's transform moves what it draws, as the tree changes it.
    @MainActor
    static func movedByItsTransform(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isMovedByItsTransform", proves: [
            VerdictSubject(ShapeContract.geometryTransform, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let moved = State(wrappedValue: false)
            let line = element == "Line"
            let paint: [any Worn] = line
                ? [Write(ShapeContract.stroke, Brush.solidColor(.red)), Write(ShapeContract.lineWidth, 4)]
                : [Write(FilledShapeContract.fill, Material.color(.red))]
            s.start {
                Specimens.page(element, figure(element) + paint + [
                    Write(ShapeContract.geometryTransform, moved.wrappedValue
                          ? (line ? ViewTransform.translate(0, 12) : .translate(24, 0)) : .identity),
                    Write(VisualElementContract.width, 40), Write(VisualElementContract.height, 40),
                ], beside: [Button("Move") { moved.wrappedValue = true }.id("change")])
            }
            let shape = try s.specimen(element)
            let before = line ? Point(x: 20, y: 20) : Point(x: 8, y: 20)
            try s.settle { try s.shows(.red, on: shape, at: before) }

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.color(of: shape, at: before) == nil }
            s.expect(try s.color(of: shape, at: before), nil, "moved away from where it stood")
        }
    }

    /// A figure in small numbers of its own - ten across - which its aspect places in a larger room.
    @MainActor
    static func small(_ element: String) -> [any Worn] {
        switch element {
        case "Line":
            [Write(LineContract.from, Point(x: 0, y: 0)), Write(LineContract.to, Point(x: 10, y: 10))]
        case "Polygon": [Write(PointsShapeContract.points, [Point(x: 0, y: 0), Point(x: 10, y: 0), Point(x: 10, y: 10)])]
        case "Polyline": [Write(PointsShapeContract.points, [Point(x: 0, y: 0), Point(x: 10, y: 10)])]
        case "Path": [Write(PathContract.geometry, PathGeometry(from: Point(x: 0, y: 0)) { path in
            path.line(to: Point(x: 10, y: 0))
            path.line(to: Point(x: 10, y: 10))
            path.close()
        })]
        default: []
        }
    }

    /// What `element`'s specimen needs to be a figure at all: a line's ends, a polygon's points, a path's geometry.
    @MainActor
    static func figure(_ element: String) -> [any Worn] {
        switch element {
        case "Line":
            [Write(LineContract.from, Point(x: 0, y: 20)), Write(LineContract.to, Point(x: 40, y: 20))]
        case "Polygon":
            [Write(PointsShapeContract.points, [Point(x: 0, y: 0), Point(x: 40, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)])]
        case "Polyline":
            [Write(PointsShapeContract.points, [Point(x: 0, y: 0), Point(x: 40, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40), Point(x: 0, y: 0)])]
        case "Path":
            [Write(PathContract.geometry, PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 40, y: 0))
                path.line(to: Point(x: 40, y: 40))
                path.line(to: Point(x: 0, y: 40))
                path.close()
            }), Write(ContentModeElementContract.contentMode, ContentMode.stretch)]
        default:
            []
        }
    }

    /// `element`'s figure with an outline to hold its dashes, ends and joins: red, two wide.
    @MainActor
    static func stroked(_ element: String) -> [any Worn] {
        figure(element) + [Write(ShapeContract.stroke, Brush.solidColor(.red)), Write(ShapeContract.lineWidth, 2.0)]
    }

    /// A point on `element`'s outline, eight wide.
    static func onOutline(_ element: String) -> Point {
        element == "Line" ? Point(x: 20, y: 20) : Point(x: 20, y: 2)
    }
}
