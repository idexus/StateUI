// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `RectangleContract` on a host: a rectangle fills its room, its corners rounded away as far as the tree says or
/// a movement sends them, and a fill from a state takes each color the state turns to.
@_spi(Host) public enum RectangleTests: ConformanceFamily {
    public static let name = "Rectangle"

    public static var cases: [ConformanceCase] {
        [
            Aspects.standsAlone("Rectangle"),
            ConformanceCase("aRectangleFillsItsRoom", proves: [
                Covered(RectangleContract.self),
            ], needs: [Covered(FilledShapeContract.fill, on: "Rectangle")]) { s in
                s.start { VStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(60)
                        .id("shape")
                }.horizontalAlignment(.start) }
                let shape = try s.element("shape")

                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red, "to its corner")
                s.expect(try s.color(of: shape, at: Point(x: 99, y: 59)), shows: .red, "to its other corner")
            },
            ConformanceCase("itsCornersAreRoundedAwayAsTheTreeSays", proves: [
                Covered(RectangleContract.cornerRadius),
            ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let square = State(wrappedValue: false)
                s.start {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .cornerRadius(square.wrappedValue ? 0 : 20)
                            .width(100)
                            .height(60)
                            .id("shape")
                        Button("Square").onClicked { square.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), nil, "the corner rounded away")
                s.expect(try s.color(of: shape, at: Point(x: 50, y: 1)), shows: .red, "the edge between the corners")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 1, y: 1)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red, "square once the tree says so")
            },
            ConformanceCase("aFillFromAStateTakesTheColorItTurnsTo", proves: [
                Covered(RectangleContract.self),
            ], needs: [Covered(FilledShapeContract.fill, on: "Rectangle"), Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let color = State(wrappedValue: Color.red)
                s.start {
                    VStack {
                        Rectangle()
                            .fill(color.projectedValue)
                            .width(100)
                            .height(60)
                            .id("shape")
                        Button("Blue").onClicked { color.wrappedValue = .blue }.id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 50, y: 30)), shows: .blue, "the color the state turned to")
            },
            ConformanceCase("itsCornersGoWhereAMovementSendsThem", proves: [
                Covered(RectangleContract.cornerRadius),
            ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = TestClock()
                let aim = Aim(Rectangle.self)
                let (sent, ended) = (Received<Bool>(), Received<MotionResult>())
                let caption = State(wrappedValue: "rounded")
                s.start(clock: clock) {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .cornerRadius(20)
                            .width(100)
                            .height(60)
                            .aim(aim)
                            .id("shape")
                        Text(caption.wrappedValue)
                        Button("Square").onClicked(policy: .ignoreWhileRunning) {
                            let run = try aim.move(
                                \.cornerRadius, to: .uniform(0), .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(true)
                            ended.values.append(try await run.result())
                            // The body is built again, saying the corners it said.
                            caption.wrappedValue = "square"
                        }
                        .id("change")
                    }
                    .horizontalAlignment(.start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), nil, "the corner rounded away")

                // The handler runs as the host runs a run's first steps; the clock waits for it.
                try s.perform(.activate, on: s.element("change"))
                s.settle { !sent.values.isEmpty }
                s.frames(of: clock, until: 1_000)
                s.settle { caption.wrappedValue == "square" }
                s.expect(
                    ended.values.map { if case .reached = $0 { true } else { false } }, [true],
                    "the movement says it arrived: \(ended.values)")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 1, y: 1)) }
                s.expect(
                    try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red,
                    "square where the movement sent it, its body built again saying what it said")
            },
        ]
    }
}
