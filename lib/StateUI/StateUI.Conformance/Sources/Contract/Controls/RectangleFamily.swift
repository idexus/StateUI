// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `RectangleContract` on a host: a rectangle fills its room, its corners rounded away as far as the tree says or
/// a movement sends them, and a fill from a state takes each color the state turns to.
@_spi(Host) public enum RectangleFamily: ConformanceFamily {
    public static let name = "Rectangle"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Rectangle"),
            ConformanceCase("aRectangleFillsItsRoom", proves: [
                VerdictSubject(RectangleContract.self),
            ], needs: [VerdictSubject(FilledShapeContract.fill, on: "Rectangle")]) { s in
                s.start { VStack {
                    Rectangle()
                        .fill(.red)
                        .width(100)
                        .height(60)
                        .id("shape")
                }.alignment(horizontal: .start) }
                let shape = try s.element("shape")

                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red, "to its corner")
                s.expect(try s.color(of: shape, at: Point(x: 99, y: 59)), shows: .red, "to its other corner")
            },
            ConformanceCase("itsCornersAreRoundedAwayAsTheTreeSays", proves: [
                VerdictSubject(RectangleContract.cornerRadius),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let square = State(wrappedValue: false)
                s.start {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .cornerRadius(square.wrappedValue ? 0 : 20)
                            .width(100)
                            .height(60)
                            .id("shape")
                        Button("Square") { square.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), nil, "the corner rounded away")
                s.expect(try s.color(of: shape, at: Point(x: 50, y: 1)), shows: .red, "the edge between the corners")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 1, y: 1)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red, "square once the tree says so")
            },
            ConformanceCase("cornersFollowTheDirectionOfTheParent", proves: [
                VerdictSubject(RectangleContract.cornerRadius),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let rtl = State(wrappedValue: false)
                s.start {
                    VStack {
                        Rectangle().fill(.red)
                            .cornerRadius(topStart: 24, topEnd: 0, bottomStart: 0, bottomEnd: 0)
                            .width(100).height(60).id("shape")
                        Button("Turn") { rtl.wrappedValue.toggle() }.id("turn")
                    }.layoutDirection(rtl.wrappedValue ? .rightToLeft : .leftToRight)
                }
                let shape = try s.element("shape")
                for step in 0...2 {
                    if step > 0 { try s.perform(.activate, on: s.element("turn")) }
                    let square = Point(x: step == 1 ? 2 : 98, y: 2)
                    let round = Point(x: step == 1 ? 98 : 2, y: 2)
                    try s.settle { try s.shows(.red, on: shape, at: square) }
                    s.expect(try s.color(of: shape, at: square), shows: .red, "square at end")
                    s.expect(try s.color(of: shape, at: round), nil, "rounded at start")
                }
            },
            ConformanceCase("aFillFromAStateTakesTheColorItTurnsTo", proves: [
                VerdictSubject(RectangleContract.self),
            ], needs: [VerdictSubject(FilledShapeContract.fill, on: "Rectangle"), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let color = State(wrappedValue: Color.red)
                s.start {
                    VStack {
                        Rectangle()
                            .fill(color.projectedValue)
                            .width(100)
                            .height(60)
                            .id("shape")
                        Button("Blue") { color.wrappedValue = .blue }.id("change")
                    }
                    .alignment(horizontal: .start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.shows(.blue, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 50, y: 30)), shows: .blue, "the color the state turned to")
            },
            ConformanceCase("itsCornersGoWhereAMovementSendsThem", proves: [
                VerdictSubject(RectangleContract.cornerRadius),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let radius = State(wrappedValue: 20.0)
                let (sent, ended, cut) = (Received<Bool>(), Received<MotionResult>(), Received<String>())
                let caption = State(wrappedValue: "rounded")
                s.start(clock: clock) {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .cornerRadius(radius.projectedValue)
                            .width(100)
                            .height(60)
                            .id("shape")
                        Text(caption.wrappedValue)
                        Button("Square", policy: .ignoreWhileRunning) {
                            // The channel is there while the rectangle shows the state.
                            let run = try radius.projectedValue.motionChannel?.move(
                                to: 0, .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(run != nil)
                            // A wait cut short is said: a cancelled run would else look like one never answered.
                            guard let run else { return }
                            do { ended.values.append(try await run.result()) } catch { cut.values.append("\(error)") }
                            // The body is built again, handing on the state it handed.
                            caption.wrappedValue = "square"
                        }
                        .id("change")
                    }
                    .alignment(horizontal: .start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), nil, "the corner rounded away")

                // The handler runs as the host runs a run's first steps; the clock waits for it.
                try s.perform(.activate, on: s.element("change"))
                s.settle { !sent.values.isEmpty }
                s.expect(sent.values, [true], "a rectangle showing the state opens its channel")
                s.expect(radius.wrappedValue, 0, "the state holds the destination as the movement is sent")
                s.turn()
                s.expect(ended.values, [], "under way until its frames ran, never at the destination at once")
                s.frames(of: clock, until: 1_000)
                s.settle { caption.wrappedValue == "square" }
                s.turn()
                s.expect(cut.values, [], "the wait for its result was cut short")
                s.expect(ended.values, [.reached], "the movement arrived")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 1, y: 1)) }
                s.expect(
                    try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red,
                    "square where the movement sent it, its body built again handing on the same state")
            },
            ConformanceCase("itsCornersTravelWhereTheDescriptionTakesThem", proves: [
                VerdictSubject(RectangleContract.cornerRadius),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let square = State(wrappedValue: false)
                s.start(clock: clock) {
                    VStack {
                        Rectangle()
                            .fill(.red)
                            .cornerRadius(square.wrappedValue ? 0 : 20)
                            .width(100)
                            .height(60)
                            .motionLaw(.eased(.milliseconds(320), curve: .linear))
                            .id("shape")
                        Button("Square") { square.wrappedValue = true }.id("change")
                    }
                    .alignment(horizontal: .start)
                }
                let shape = try s.element("shape")
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 50, y: 30)) }
                s.expect(try s.color(of: shape, at: Point(x: 4, y: 4)), nil, "rounded away four points in, at rest")

                // Half-way the radius is near ten: four points in is drawn, and the corner's tip is not yet.
                try s.perform(.activate, on: s.element("change"))
                s.frames(of: clock, until: 160)
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 4, y: 4)) }
                s.expect(try s.color(of: shape, at: Point(x: 4, y: 4)), shows: .red, "half-way, four points in is drawn")
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), nil, "and the tip is still rounded away")

                s.frames(of: clock, until: 1_000)
                try s.settle { try s.shows(.red, on: shape, at: Point(x: 1, y: 1)) }
                s.expect(try s.color(of: shape, at: Point(x: 1, y: 1)), shows: .red, "square where the description took it")
            },
        ]
    }
}
