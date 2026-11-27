// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `PointsShapeContract` on a host: a shape drawn through points follows the points the tree gives it, and fills a
/// self-crossing outline as its rule says - a polygon, a polyline.
@_spi(Host) public enum PointsShapeFamily: ConformanceFamily {
    public static let name = "PointsShape"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("Polygon.aPolygonIsFilledInsideItsPoints", proves: [
                VerdictSubject(PointsShapeContract.points, on: PolygonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let moved = State(wrappedValue: false)
                s.start {
                    VStack {
                        Polygon(moved.wrappedValue
                                ? [Point(x: 40, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)]
                                : [Point(x: 0, y: 0), Point(x: 40, y: 0), Point(x: 0, y: 40)])
                            .fill(.blue).contentMode(.center).width(40).height(40).id("shape")
                        Button("Move").onClicked { moved.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 8, y: 8)) }
                s.expect(try s.color(of: shape, at: Point(x: 32, y: 32)), nil, "outside its points")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 32, y: 32)) }
                s.expect(try s.color(of: shape, at: Point(x: 8, y: 8)), nil, "the points the tree moved")
            },
            ConformanceCase("Polygon.aFigureCrossingItselfIsFilledByItsRule", proves: [
                VerdictSubject(PointsShapeContract.fillRule, on: PolygonContract.self), VerdictSubject(PointsShapeContract.points, on: PolygonContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let rule = State(wrappedValue: FillRule.evenOdd)
                s.start {
                    VStack {
                        Polygon(PolygonFamily.woundTwice).fillRule(rule.wrappedValue).fill(.blue).contentMode(.center)
                            .width(40).height(40).id("shape")
                        Button("Nonzero").onClicked { rule.wrappedValue = .nonzero }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 2, y: 2)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 20)), nil, "even and odd: the middle, gone round twice, empty")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 20, y: 20)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 20)), shows: .blue, "nonzero: the middle filled")
            },
            ConformanceCase("Polyline.aPolylineIsDrawnThroughItsPoints", proves: [
                VerdictSubject(PointsShapeContract.points, on: PolylineContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let moved = State(wrappedValue: false)
                s.start {
                    VStack {
                        // Down the two sides, the figure as tall as its room, and across at the height read.
                        Polyline(moved.wrappedValue ? PolylineFamily.across(at: 30) : PolylineFamily.across(at: 10))
                            .stroke(.red).lineWidth(4).contentMode(.center).width(40).height(40).id("shape")
                        Button("Move").onClicked { moved.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 20, y: 10)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 10)), shows: .red, "through its points")
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 30)), nil, "nowhere else")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 20, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 30)), shows: .red, "through the points the tree moved")
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 10)), nil, "the points the tree moved")
            },
            ConformanceCase("Polyline.aFilledPolylineCrossingItselfIsFilledByItsRule", proves: [
                VerdictSubject(PointsShapeContract.fillRule, on: PolylineContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let rule = State(wrappedValue: FillRule.evenOdd)
                s.start {
                    VStack {
                        Polyline(PolygonFamily.woundTwice).fillRule(rule.wrappedValue).fill(.blue).contentMode(.center)
                            .width(40).height(40).id("shape")
                        Button("Nonzero").onClicked { rule.wrappedValue = .nonzero }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 2, y: 2)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 20)), nil, "even and odd: the middle empty")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 20, y: 20)) }
                s.expect(try s.color(of: shape, at: Point(x: 20, y: 20)), shows: .blue, "nonzero: the middle filled")
            },
        ]
    }
}
