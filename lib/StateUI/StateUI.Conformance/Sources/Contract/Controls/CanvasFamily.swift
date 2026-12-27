// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `CanvasContract` on a host: its instructions drawn in order and drawn again when the tree changes them, and a
/// press heard where it went down, where it was dragged and where it was let go, in the canvas's own points.
@_spi(Host) public enum CanvasFamily: ConformanceFamily {
    public static let name = "Canvas"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Canvas"),
            ConformanceCase("itsInstructionsAreDrawnInOrder", proves: [
                VerdictSubject(CanvasContract.drawing),
            ]) { s in
                s.start {
                    VStack {
                        Canvas {
                            Draw.fillColor(.red)
                            Draw.fillRectangle(x: 0, y: 0, width: 80, height: 40)
                            Draw.fillColor(.blue)
                            Draw.fillRectangle(x: 50, y: 0, width: 20, height: 40)
                        }
                        .width(100).height(40).id("canvas")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let canvas = try s.element("canvas")

                try s.settle { try s.shows(.red, on: canvas, at: Point(x: 10, y: 20)) }
                s.expect(try s.color(of: canvas, at: Point(x: 10, y: 20)), shows: .red, "the first fill")
                s.expect(try s.color(of: canvas, at: Point(x: 60, y: 20)), shows: .blue, "the later fill over it")
                s.expect(try s.color(of: canvas, at: Point(x: 95, y: 20)), nil, "nothing past both")
            },
            ConformanceCase("aCurveCanBeFilledAndStroked", proves: [VerdictSubject(CanvasContract.drawing)]) { s in
                let arch = PathGeometry(from: Point(x: 10, y: 40)) { path in
                    path.quadratic(to: Point(x: 70, y: 40), control: Point(x: 40, y: 0))
                }
                s.start {
                    Canvas {
                        Draw.fillColor(.red)
                        Draw.fillPath(arch)
                        Draw.strokeColor(.blue)
                        Draw.lineWidth(8)
                        Draw.strokePath(arch)
                    }.width(80).height(50).id("arch")
                }
                let canvas = try s.element("arch")
                let peak = Point(x: 40, y: 20)
                try s.settle { try s.shows(.blue, on: canvas, at: peak) }
                s.expect(try s.color(of: canvas, at: peak), shows: .blue, "the curved edge")
                s.expect(try s.color(of: canvas, at: Point(x: 40, y: 38)), shows: .red, "fill leaves the baseline unstroked")
                s.expect(try s.color(of: canvas, at: Point(x: 40, y: 8)), nil, "outside the curve")
            },
            ConformanceCase("theDrawingFollowsItsSizeAndSamples", proves: [
                VerdictSubject(CanvasContract.program), VerdictSubject(CanvasContract.drawing),
                VerdictSubject(CanvasContract.input),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let share = State(wrappedValue: 0.25)
                let amount = State(wrappedValue: 0.25)
                let wide = State(wrappedValue: false)
                s.start {
                    VStack {
                        Canvas(sampling: share.projectedValue) { size, sample in
                            if sample.value > 0 {
                                Draw.fillColor(.red)
                                Draw.fillRectangle(x: 0, y: 0, width: sample.value * size.width, height: size.height)
                            }
                        }.width(wide.wrappedValue ? 100 : 60).height(30).id("samples")
                        Canvas(value: amount.wrappedValue) { size, value in
                            Draw.fillColor(.blue)
                            Draw.fillRectangle(x: 0, y: 0, width: size.width * value, height: size.height)
                        }.width(100).height(30).id("value")
                        Button("Change") {
                            share.wrappedValue = 0.75
                            amount.wrappedValue = 0.75
                        }
                        .id("change")
                        Button("Widen") { wide.wrappedValue = true }.id("widen")
                        Button("Clear") { share.wrappedValue = 0 }.id("clear")
                    }
                }
                let samples = try s.element("samples"), value = try s.element("value")
                // This point is inside both surfaces and only the wider fill reaches it.
                let middle = Point(x: 35, y: 15), edge = Point(x: 52, y: 15)
                try s.settle { try s.shows(.red, on: samples, at: Point(x: 5, y: 15)) }
                s.expect(try s.color(of: samples, at: middle), nil, "outside the initial portion")
                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.red, on: samples, at: middle) }
                try s.settle { try s.shows(.blue, on: value, at: edge) }
                s.expect(try s.color(of: samples, at: edge), nil, "the narrow fill stops at 45")
                try s.perform(.activate, on: s.element("widen"))
                try s.settle { try s.shows(.red, on: samples, at: edge) }
                s.expect(try s.color(of: samples, at: edge), shows: .red, "the current sample in the wider room")
                try s.perform(.activate, on: s.element("clear"))
                try s.settle { try s.color(of: samples, at: middle) == nil }
                s.expect(try s.color(of: samples, at: edge), nil, "an empty program clears the previous frame")
                s.expect(try s.color(of: value, at: edge), shows: .blue, "the other canvas was unchanged")
            },
            ConformanceCase("aWholeTurnFillsTheWholeOval", proves: [VerdictSubject(CanvasContract.drawing)]) { s in
                s.start {
                    VStack {
                        Canvas {
                            Draw.fillColor(.red)
                            Draw.fillArc(
                                x: 0, y: 0, width: 40, height: 40, startAngle: 0, endAngle: 360, clockwise: false)
                            Draw.fillArc(
                                x: 50, y: 0, width: 40, height: 40, startAngle: 90, endAngle: -270, clockwise: true)
                        }
                        .width(90).height(40).id("canvas")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let canvas = try s.element("canvas")

                try s.settle { try s.shows(.red, on: canvas, at: Point(x: 20, y: 20)) }
                for point in [Point(x: 20, y: 20), Point(x: 20, y: 4), Point(x: 4, y: 20), Point(x: 70, y: 20), Point(x: 70, y: 36)] {
                    s.expect(try s.color(of: canvas, at: point), shows: .red, "a whole turn, at \(point.x), \(point.y)")
                }
                s.expect(try s.color(of: canvas, at: Point(x: 2, y: 2)), nil, "the oval's corner stands empty")
            },
            ConformanceCase("aDrawingTheTreeChangesIsDrawnAgain", proves: [
                VerdictSubject(CanvasContract.drawing),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let blue = State(wrappedValue: false)
                s.start {
                    VStack {
                        Canvas {
                            Draw.fillColor(blue.wrappedValue ? .blue : .red)
                            Draw.fillRectangle(x: 0, y: 0, width: 40, height: 40)
                        }
                        .width(40).height(40).id("canvas")
                        Button("Blue") { blue.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let canvas = try s.element("canvas")
                try s.settle { try s.shows(.red, on: canvas, at: Point(x: 20, y: 20)) }

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: canvas, at: Point(x: 20, y: 20)) }
                s.expect(try s.color(of: canvas, at: Point(x: 20, y: 20)), shows: .blue)
            },
            ConformanceCase("aDrawingTheTreeEmptiesLeavesTheCanvasBare", proves: [
                VerdictSubject(CanvasContract.drawing),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let drawn = State(wrappedValue: true)
                s.start {
                    VStack {
                        Canvas {
                            if drawn.wrappedValue {
                                Draw.fillColor(.red)
                                Draw.fillRectangle(x: 0, y: 0, width: 40, height: 40)
                            }
                        }
                        .width(40).height(40).id("canvas")
                        Button("Clear") { drawn.wrappedValue = false }.id("change")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let canvas = try s.element("canvas")
                try s.settle { try s.shows(.red, on: canvas, at: Point(x: 20, y: 20)) }

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.color(of: canvas, at: Point(x: 20, y: 20)) == nil }
                s.expect(try s.color(of: canvas, at: Point(x: 20, y: 20)), nil, "a drawing of nothing leaves nothing drawn")
            },
        ]
    }
}
