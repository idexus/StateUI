// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitShapeViewTests: XCTestCase {
    func testAGradientFillsTheShapeBeyondItsFirstAndLastStop() throws {
        let stops = [GradientStop(.red, 0), GradientStop(.blue, 1)]
        let brushes: [Brush] = [
            .linearGradient(stops, from: Point(x: 0.25, y: 0), to: Point(x: 0.75, y: 0)),
            .linearGradient(stops, from: .zero, to: Point(x: 0.5, y: 0.5)),
            .radialGradient(stops, center: Point(x: 0.5, y: 0.5), radius: 0.2),
        ]
        let view = AppKitShapeView(kind: .rectangle)
        view.frame = NSRect(x: 0, y: 0, width: 120, height: 40)
        for (index, fill) in brushes.enumerated() {
            view.apply(
                fill: fill.memberValue, stroke: nil, lineWidth: 0, dash: [], dashOffset: 0, lineCap: 0, lineJoin: 0,
                miterLimit: 10, aspect: .stretch, geometryTransform: nil, geometry: .rectangle([0, 0, 0, 0]))
            let image = try bitmap(of: view)
            XCTAssertEqual(pixels(in: image) { $0.alphaComponent > 0.99 }, 120 * 40, "brush \(index)")
            let far = try XCTUnwrap(image.colorAt(x: 115, y: 20))
            XCTAssertGreaterThan(far.blueComponent, 0.9)
            if index == 0 { XCTAssertGreaterThan(try XCTUnwrap(image.colorAt(x: 5, y: 20)).redComponent, 0.9) }
        }
    }

    @MainActor
    func testLineKeepsAuthoredPointsAndScalesItsDashUnitsByStrokeWidth() {
        let view = AppKitShapeView(kind: .line)
        view.frame = NSRect(x: 0, y: 0, width: 72, height: 33)
        view.apply(
            fill: nil,
            stroke: brush(.cornflowerBlue),
            lineWidth: 4,
            dash: [3, 2],
            dashOffset: 2.5,
            lineCap: LineCap.round.rawValue,
            lineJoin: LineJoin.miter.rawValue,
            miterLimit: 10,
            aspect: .center,
            geometryTransform: nil,
            geometry: .line(x1: 2, y1: 3, x2: 70, y2: 30))

        let path = view.pathForTesting(in: view.bounds)

        XCTAssertEqual(path.element(at: 0).points.first, NSPoint(x: 2, y: 3))
        XCTAssertEqual(path.element(at: 1).points.first, NSPoint(x: 70, y: 30))
        XCTAssertEqual(view.dashPatternForTesting, [12, 8])
        XCTAssertEqual(view.dashPhaseForTesting, 10)
        XCTAssertEqual(path.lineCapStyle, .round)
    }

    /// A rectangle and an ellipse fill their room, then move by the shape's own transform, as a geometry of the
    /// shape's own does: a lean leans them.
    @MainActor
    func testARectangleAndAnEllipseMoveByTheShapesTransform() {
        let skew = [1, 0, 0.5, 1, 0, 0.0]
        // A square 40 wide leans to 60; a circle 40 across to twice 20 times the root of 1.25.
        for (kind, width) in [(AppKitShapeKind.rectangle, 60.0), (.ellipse, 40 * (1.25).squareRoot())] {
            let view = AppKitShapeView(kind: kind)
            view.apply(
                fill: brush(.red), stroke: nil, lineWidth: 0, dash: [], dashOffset: 0, lineCap: 0, lineJoin: 0,
                miterLimit: 10, aspect: .fit, geometryTransform: skew,
                geometry: kind == .rectangle ? .rectangle([0, 0, 0, 0]) : .ellipse)

            let bounds = view.pathForTesting(in: NSRect(x: 0, y: 0, width: 40, height: 40)).cgPath.boundingBoxOfPath

            XCTAssertEqual(bounds.width, width, accuracy: 0.5, "\(kind): leaning by half its height")
        }
    }

    @MainActor
    func testPolygonClosesItsNativePathAndUsesTheRequestedWindingRule() {
        let view = AppKitShapeView(kind: .polygon)
        view.apply(
            fill: brush(.red),
            stroke: nil,
            lineWidth: 1,
            dash: [],
            dashOffset: 0,
            lineCap: 0,
            lineJoin: 0,
            miterLimit: 10,
            aspect: .center,
            geometryTransform: nil,
            geometry: .points([0, 0, 40, 0, 20, 30], fillRule: FillRule.evenOdd.rawValue))

        let path = view.pathForTesting(in: NSRect(x: 0, y: 0, width: 40, height: 30))

        XCTAssertTrue((0..<path.elementCount).contains {
            path.element(at: $0).type == .closePath
        })
        XCTAssertEqual(path.windingRule, .evenOdd)
    }

    @MainActor
    func testAFittedShapeIsCenteredWithoutChangingItsProportions() {
        let view = AppKitShapeView(kind: .polyline)
        view.apply(
            fill: nil,
            stroke: brush(.black),
            lineWidth: 1,
            dash: [],
            dashOffset: 0,
            lineCap: 0,
            lineJoin: 0,
            miterLimit: 10,
            aspect: .fit,
            geometryTransform: nil,
            geometry: .points([0, 0, 100, 50], fillRule: FillRule.nonzero.rawValue))

        let bounds = view.pathForTesting(in: NSRect(x: 0, y: 0, width: 200, height: 200))
            .bounds

        XCTAssertEqual(bounds, NSRect(x: 0, y: 50, width: 200, height: 100))
    }

    @MainActor
    func testPathDrawsLinesCurvesAndClosure() {
        let view = AppKitShapeView(kind: .path)
        view.apply(
            fill: brush(.gold),
            stroke: nil,
            lineWidth: 1,
            dash: [],
            dashOffset: 0,
            lineCap: 0,
            lineJoin: 0,
            miterLimit: 10,
            aspect: .center,
            geometryTransform: nil,
            geometry: .path(PathGeometry(from: Point(x: 0, y: 40)) { path in
                path.line(to: Point(x: 20, y: 0))
                path.cubic(to: Point(x: 40, y: 40), control1: Point(x: 25, y: 5), control2: Point(x: 35, y: 5))
                path.close()
            }.arcsAsCubics))

        let path = view.pathForTesting(in: NSRect(x: 0, y: 0, width: 40, height: 40))
        let types = (0..<path.elementCount).map { path.element(at: $0).type }

        XCTAssertEqual(path.bounds, NSRect(x: 0, y: 0, width: 40, height: 40))
        XCTAssertTrue(types.contains(.cubicCurveTo))
        XCTAssertTrue(types.contains(.closePath))
    }

    @MainActor
    func testArcEndsAtItsAuthoredPoint() {
        let view = AppKitShapeView(kind: .path)
        view.apply(
            fill: nil,
            stroke: brush(.black),
            lineWidth: 1,
            dash: [],
            dashOffset: 0,
            lineCap: 0,
            lineJoin: 0,
            miterLimit: 10,
            aspect: .center,
            geometryTransform: nil,
            geometry: .path(PathGeometry(from: Point(x: 0, y: 20)) { path in
                path.arc(to: Point(x: 40, y: 20), radii: Size(width: 20, height: 20), rotation: 0, size: .small, sweep: .clockwise)
            }.arcsAsCubics))

        let path = view.pathForTesting(in: NSRect(x: 0, y: 0, width: 40, height: 20))
        let curves = (0..<path.elementCount)
            .map { path.element(at: $0) }
            .filter { $0.type == .cubicCurveTo }

        XCTAssertFalse(curves.isEmpty)
        XCTAssertEqual(curves.last?.points.last?.x ?? -1, 40, accuracy: 0.000_001)
        XCTAssertEqual(curves.last?.points.last?.y ?? -1, 20, accuracy: 0.000_001)
    }

    @MainActor
    func testHostPatchMapsShapeGeometryAndStrokeProperties() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var line = HostPatch(id: .named("line"), type: .line)
        line.properties[.from] = .numbers([1, 2])
        line.properties[.to] = .numbers([41, 22])
        line.properties[ShapeContract.stroke.token] = brush(.black)
        line.properties[ShapeContract.lineWidth.token] = .number(3)
        line.properties[.dash] = .numbers([2, 1])
        line.properties[.contentMode] = .enumeration(ContentMode.center.rawValue)
        host.applyForTesting(tree(line))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("line")) as? AppKitShapeView)
        let path = native.pathForTesting(in: NSRect(x: 0, y: 0, width: 42, height: 24))

        XCTAssertEqual(path.element(at: 0).points.first, NSPoint(x: 1, y: 2))
        XCTAssertEqual(path.element(at: 1).points.first, NSPoint(x: 41, y: 22))
        XCTAssertEqual(native.dashPatternForTesting, [6, 3])
    }

    @MainActor
    func testHostPatchMapsTheStructuredShapeRenderTransform() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        var line = HostPatch(id: .named("line"), type: .line)
        line.properties[.from] = .numbers([1, 2])
        line.properties[.to] = .numbers([21, 12])
        line.properties[.contentMode] = .enumeration(ContentMode.center.rawValue)
        line.properties[.geometryTransform] = .values([
            .number(1), .number(0), .number(0),
            .number(1), .number(10), .number(20),
        ])
        host.applyForTesting(tree(line))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("line")) as? AppKitShapeView)
        let path = native.pathForTesting(in: NSRect(x: 0, y: 0, width: 22, height: 14))

        XCTAssertEqual(path.element(at: 0).points.first, NSPoint(x: 11, y: 22))
        XCTAssertEqual(path.element(at: 1).points.first, NSPoint(x: 31, y: 32))
    }

    /// Every shape strokes as its properties say: the stroke's width, its dash
    /// and the dash's offset, both in units of that width, its caps, its joins
    /// and its miter limit.
    @MainActor
    func testHostPatchStrokesEveryShapeAsItsPropertiesSay() throws {
        for (type, geometry) in Self.shapes {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var shape = HostPatch(id: .named("shape"), type: type)
            shape.properties = geometry.merging([
                ShapeContract.stroke.token: brush(.black),
                ShapeContract.lineWidth.token: .number(2),
                .dash: .numbers([3, 1]),
                .dashPhase: .number(0.5),
                .lineCap: .enumeration(LineCap.square.rawValue),
                .lineJoin: .enumeration(LineJoin.round.rawValue),
                .miterLimit: .number(4),
            ]) { $1 }
            host.applyForTesting(tree(shape))

            let native = try XCTUnwrap(
                host.viewForTesting(id: .named("shape")) as? AppKitShapeView, type.name)
            let path = native.pathForTesting(in: NSRect(x: 0, y: 0, width: 40, height: 20))
            XCTAssertEqual(path.lineWidth, 2, type.name)
            XCTAssertEqual(path.lineCapStyle, .square, type.name)
            XCTAssertEqual(path.lineJoinStyle, .round, type.name)
            XCTAssertEqual(path.miterLimit, 4, type.name)
            XCTAssertEqual(native.dashPatternForTesting, [6, 2], type.name)
            XCTAssertEqual(native.dashPhaseForTesting, 1, type.name)
        }
    }

    /// Every shape draws its fill inside its outline and its stroke along it,
    /// each in its brush's color. A line holds no area to fill.
    @MainActor
    func testEveryShapeDrawsItsFillAndItsStroke() throws {
        for (type, geometry) in Self.shapes {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var shape = HostPatch(id: .named("shape"), type: type)
            shape.properties = geometry.merging([
                .fill: brush(.red),
                ShapeContract.stroke.token: brush(.blue),
                ShapeContract.lineWidth.token: .number(4),
            ]) { $1 }
            host.applyForTesting(tree(shape))

            let native = try XCTUnwrap(host.viewForTesting(id: .named("shape")), type.name)
            native.frame = NSRect(x: 0, y: 0, width: 40, height: 20)
            let drawn = try bitmap(of: native)
            let filled = pixels(in: drawn) { $0.redComponent > 0.8 && $0.blueComponent < 0.3 }
            let stroked = pixels(in: drawn) { $0.blueComponent > 0.8 && $0.redComponent < 0.3 }
            XCTAssertGreaterThan(stroked, 0, type.name)
            if type == .line {
                XCTAssertEqual(filled, 0, type.name)
            } else {
                XCTAssertGreaterThan(filled, 0, type.name)
            }
        }
    }

    /// A line, a path, a polygon and a polyline are drawn from their own
    /// numbers: the aspect places that drawing in the room, the render
    /// transform then moves what was drawn, and a fill rule reaches the
    /// outline it applies to.
    @MainActor
    func testHostPatchPlacesAndMovesEveryAuthoredGeometry() throws {
        let authored: [(NodeType, [PropertyKey: MemberValue])] = [
            (.line, [.from: .numbers([0, 0]), .to: .numbers([100, 50])]),
            (.path, [.geometry: PathGeometry(from: Point(x: 0, y: 0)) { path in
                path.line(to: Point(x: 100, y: 50))
            }.memberValue]),
            (.polygon, [
                .points: .numbers([0, 0, 100, 0, 100, 50]),
                .fillRule: .enumeration(FillRule.nonzero.rawValue),
            ]),
            (.polyline, [
                .points: .numbers([0, 0, 100, 50]),
                .fillRule: .enumeration(FillRule.nonzero.rawValue),
            ]),
        ]
        let room = NSRect(x: 0, y: 0, width: 200, height: 200)

        for (type, geometry) in authored {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var fitted = HostPatch(id: .named("fitted"), type: type)
            fitted.properties = geometry.merging([.contentMode: .enumeration(ContentMode.fit.rawValue)]) { $1 }
            var moved = HostPatch(id: .named("moved"), type: type)
            moved.properties = geometry.merging([
                .contentMode: .enumeration(ContentMode.stretch.rawValue),
                .geometryTransform: .values([
                    .number(1), .number(0), .number(0),
                    .number(1), .number(10), .number(20),
                ]),
            ]) { $1 }
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.children = .arranged([fitted, moved])
            host.applyForTesting(tree(stack))

            let nativeFitted = try XCTUnwrap(
                host.viewForTesting(id: .named("fitted")) as? AppKitShapeView, type.name)
            let nativeMoved = try XCTUnwrap(
                host.viewForTesting(id: .named("moved")) as? AppKitShapeView, type.name)
            let fittedPath = nativeFitted.pathForTesting(in: room)
            XCTAssertEqual(fittedPath.bounds, NSRect(x: 0, y: 50, width: 200, height: 100), type.name)
            XCTAssertEqual(
                nativeMoved.pathForTesting(in: room).bounds,
                NSRect(x: 10, y: 20, width: 200, height: 200),
                type.name)
            if type == .polygon || type == .polyline {
                XCTAssertEqual(fittedPath.windingRule, .nonZero, type.name)
            }
        }
    }

    func testCornerOrderFollowsTheInheritedDirectionWithoutNewRadii() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var inherited = HostPatch(id: .named("reading"), type: .rectangle)
        inherited.properties[.cornerRadius] = .numbers([1, 2, 3, 4])
        var fixed = HostPatch(id: .named("fixed"), type: .rectangle)
        fixed.properties = inherited.properties
        fixed.properties[.layoutDirection] = LayoutDirection.leftToRight.memberValue
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties[.layoutDirection] = LayoutDirection.leftToRight.memberValue
        stack.children = .arranged([inherited, fixed])
        host.applyForTesting(tree(stack))
        let reading = try XCTUnwrap(host.viewForTesting(id: .named("reading")) as? AppKitShapeView)
        let staying = try XCTUnwrap(host.viewForTesting(id: .named("fixed")) as? AppKitShapeView)
        XCTAssertEqual(reading.cornersForTesting, [1, 2, 4, 3])
        for direction in [LayoutDirection.rightToLeft, .leftToRight] {
            var turn = HostPatch(id: .named("stack"), type: .stack)
            turn.properties[.layoutDirection] = direction.memberValue
            host.applyForTesting(tree(turn))
            XCTAssertEqual(reading.cornersForTesting, direction == .rightToLeft ? [2, 1, 3, 4] : [1, 2, 4, 3])
            XCTAssertEqual(staying.cornersForTesting, [1, 2, 4, 3])
        }
    }

    /// A rectangle's corner radius rounds its outline; without one its
    /// corners stay square.
    @MainActor
    func testARectanglesCornerRadiusRoundsItsOutline() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var rounded = HostPatch(id: .named("rounded"), type: .rectangle)
        rounded.properties[.cornerRadius] = .number(8)
        let square = HostPatch(id: .named("square"), type: .rectangle)
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([rounded, square])
        host.applyForTesting(tree(stack))

        func curves(_ id: String) throws -> Int {
            let native = try XCTUnwrap(
                host.viewForTesting(id: .named(id)) as? AppKitShapeView, id)
            let path = native.pathForTesting(in: NSRect(x: 0, y: 0, width: 60, height: 40))
            return (0..<path.elementCount).filter { path.element(at: $0).type == .cubicCurveTo }.count
        }
        XCTAssertGreaterThan(try curves("rounded"), 0)
        XCTAssertEqual(try curves("square"), 0)
    }

    /// One of each shape, with a geometry filling a room of 40 by 20.
    private static let shapes: [(NodeType, [PropertyKey: MemberValue])] = [
        (.rectangle, [:]),
        (.ellipse, [:]),
        (.line, [.from: .numbers([0, 10]), .to: .numbers([40, 10])]),
        (.path, [.geometry: PathGeometry(from: Point(x: 0, y: 0)) { path in
            path.line(to: Point(x: 40, y: 0))
            path.line(to: Point(x: 40, y: 20))
            path.line(to: Point(x: 0, y: 20))
            path.close()
        }.memberValue]),
        (.polygon, [.points: .numbers([0, 0, 40, 0, 40, 20, 0, 20])]),
        (.polyline, [.points: .numbers([0, 0, 40, 0, 40, 20, 0, 20])]),
    ]

    /// How many pixels of `bitmap` are ones `matches` accepts, among those
    /// drawn at all.
    private func pixels(in bitmap: NSBitmapImageRep, where matches: (NSColor) -> Bool) -> Int {
        var count = 0
        for x in 0..<bitmap.pixelsWide {
            for y in 0..<bitmap.pixelsHigh {
                if let color = bitmap.colorAt(x: x, y: y), color.alphaComponent > 0.8, matches(color) {
                    count += 1
                }
            }
        }
        return count
    }

    private func brush(_ color: Color) -> MemberValue {
        Brush.solidColor(color).memberValue
    }
}

private extension NSBezierPath {
    func element(at index: Int) -> (type: NSBezierPath.ElementType, points: [NSPoint]) {
        var points = Array(repeating: NSPoint.zero, count: 3)
        let type = element(at: index, associatedPoints: &points)
        let count: Int
        switch type {
        case .moveTo, .lineTo: count = 1
        case .cubicCurveTo: count = 3
        case .quadraticCurveTo: count = 2
        case .closePath: count = 0
        @unknown default: count = 0
        }
        return (type, Array(points.prefix(count)))
    }
}

#endif
