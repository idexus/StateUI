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
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let canvas = try s.element("canvas")

                try s.settle { try s.shows(.red, on: canvas, at: Point(x: 10, y: 20)) }
                s.expect(try s.color(of: canvas, at: Point(x: 10, y: 20)), shows: .red, "the first fill")
                s.expect(try s.color(of: canvas, at: Point(x: 60, y: 20)), shows: .blue, "the later fill over it")
                s.expect(try s.color(of: canvas, at: Point(x: 95, y: 20)), nil, "nothing past both")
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
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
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
                        Button("Blue").onClicked { blue.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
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
                        Button("Clear").onClicked { drawn.wrappedValue = false }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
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
