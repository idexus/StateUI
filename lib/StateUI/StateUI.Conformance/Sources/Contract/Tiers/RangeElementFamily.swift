// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `RangeElementContract` on a host, on each element wearing the tier, in the place it stands.
@_spi(Host) public enum RangeElementFamily: ConformanceFamily {
    public static let name = "RangeElement"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("Slider.aSliderShowsItsRangeAndItsValue", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.minimum, on: SliderContract.self),
                VerdictSubject(RangeElementContract.maximum, on: SliderContract.self),
            ]) { s in
                let level = State(wrappedValue: 2.5)
                s.start { VStack { Slider(level.projectedValue).minimum(0).maximum(10).id("slider") } }
                let slider = try s.element("slider")

                s.expect(try s.held(RangeElementContract.minimum, on: slider), 0)
                s.expect(try s.held(RangeElementContract.maximum, on: slider), 10)
                s.expect(try s.held(RangeElementContract.value, on: slider), 2.5, within: 1e-9)
            },
            ConformanceCase("Slider.aRangeTheTreeChangesKeepsTheThumbsValue", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.maximum, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let top = State(wrappedValue: 10.0)
                let level = State(wrappedValue: 4.0)
                s.start {
                    VStack {
                        Slider(level.projectedValue).minimum(0).maximum(top.wrappedValue).id("slider")
                        Button("Narrow") { top.wrappedValue = 8 }.id("narrow")
                    }
                }
                let slider = try s.element("slider")

                try s.perform(.activate, on: s.element("narrow"))
                try s.settle { try s.held(RangeElementContract.maximum, on: slider) == 8 }

                s.expect(try s.held(RangeElementContract.maximum, on: slider), 8)
                s.expect(try s.held(RangeElementContract.value, on: slider), 4, within: 1e-9)
            },
            ConformanceCase("Slider.aRangeWidenedOverItsValueShowsIt", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.maximum, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let top = State(wrappedValue: 10.0)
                let level = State(wrappedValue: 15.0)
                s.start {
                    VStack {
                        Slider(level.projectedValue).minimum(0).maximum(top.wrappedValue).id("control")
                        Button("Widen") { top.wrappedValue = 20 }.id("widen")
                    }
                }
                let control = try s.element("control")
                try s.settle { try s.held(RangeElementContract.value, on: control) == 10 }

                try s.perform(.activate, on: s.element("widen"))
                try s.settle { try s.held(RangeElementContract.maximum, on: control) == 20 }
                try s.settle { try s.held(RangeElementContract.value, on: control) == 15 }
                s.expect(try s.held(RangeElementContract.value, on: control), 15, "the value its state holds, no longer at an end")
                s.expect(level.wrappedValue, 15)
            },
            ConformanceCase("Slider.aRangeMovedPastItsValueTakesTheValueWrittenWithIt", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.minimum, on: SliderContract.self), VerdictSubject(RangeElementContract.maximum, on: SliderContract.self),
                VerdictSubject(RangeElementContract.valueChanged, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let range = State(wrappedValue: 0.0...10.0)
                let level = State(wrappedValue: 4.0)
                let heard = Received<Double>()
                s.start {
                    VStack {
                        Slider(level.projectedValue).minimum(range.wrappedValue.lowerBound)
                            .maximum(range.wrappedValue.upperBound).onValueChanged { heard.values.append($0) }.id("slider")
                        Button("Up") {
                            range.wrappedValue = 20...30
                            level.wrappedValue = 25
                        }.id("up")
                        Button("Down") {
                            range.wrappedValue = -30 ... -20
                            level.wrappedValue = -25
                        }.id("down")
                    }
                }
                let slider = try s.element("slider")

                try s.perform(.activate, on: s.element("up"))
                try s.settle { try s.held(RangeElementContract.minimum, on: slider) == 20 }
                // The state's write travels to the control, standing at the range's end on its way.
                try s.settle { try s.held(RangeElementContract.value, on: slider) == 25 }
                s.expect(try s.held(RangeElementContract.value, on: slider), 25, within: 1e-9, "wholly above the value")
                try s.perform(.activate, on: s.element("down"))
                try s.settle { try s.held(RangeElementContract.maximum, on: slider) == -20 }
                // The state's write travels to the control, standing at the range's end on its way.
                try s.settle { try s.held(RangeElementContract.value, on: slider) == -25 }
                s.expect(try s.held(RangeElementContract.value, on: slider), -25, within: 1e-9, "wholly below the value")
                s.expect(level.wrappedValue, -25)
                s.turn()
                s.expect(heard.values, [], "the program's writes are heard by nobody")
            },
            ConformanceCase("Slider.aStateWriteTravelsToTheThumbUnheard", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.valueChanged, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let level = State(wrappedValue: 0.25)
                let heard = Received<Double>()
                s.start(clock: clock) {
                    VStack {
                        Slider(level.projectedValue).onValueChanged { heard.values.append($0) }.id("slider")
                        Button("Full") { level.wrappedValue = 1 }.id("full")
                    }
                }
                let slider = try s.element("slider")

                try s.perform(.activate, on: s.element("full"))
                s.frames(of: clock, until: 2_000)

                s.expect(try s.held(RangeElementContract.value, on: slider), 1, within: 1e-9, "the thumb traveled to it")
                s.turn()
                s.expect(heard.values, [], "and no frame of its movement was heard as the user's")
            },
            ConformanceCase("Slider.aMovementSentThroughItsStatesChannelMovesEveryThumb", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.valueChanged, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let level = State(wrappedValue: 0.25)
                let (heard, sent, ended) = (Received<Double>(), Received<Bool>(), Received<MotionResult>())
                let cut = Received<String>()
                s.start(clock: clock) {
                    VStack {
                        Slider(level.projectedValue).onValueChanged { heard.values.append($0) }.id("slider")
                        Slider(level.projectedValue).id("beside")
                        Button("Full", policy: .ignoreWhileRunning) {
                            // The channel is there while a thumb shows the state.
                            let run = try level.projectedValue.motionChannel?.move(
                                to: 1, .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(run != nil)
                            // A wait cut short is said: a cancelled run would else look like one never answered.
                            guard let run else { return }
                            do { ended.values.append(try await run.result()) } catch { cut.values.append("\(error)") }
                        }
                        .id("full")
                    }
                }
                let (slider, beside) = (try s.element("slider"), try s.element("beside"))

                // The handler runs as the host runs a run's first steps; the clock waits for it.
                try s.perform(.activate, on: s.element("full"))
                s.settle { !sent.values.isEmpty }
                s.expect(sent.values, [true], "a thumb showing the state opens its channel")
                s.expect(level.wrappedValue, 1, "the state holds the destination as the movement is sent")
                s.turn()
                s.expect(ended.values, [], "under way until its frames ran, never at the destination at once")
                s.frames(of: clock, until: 1_000)
                s.settle { !ended.values.isEmpty || !cut.values.isEmpty }

                s.turn()
                s.expect(cut.values, [], "the wait for its result was cut short")
                s.expect(ended.values, [.reached], "the movement arrived")
                s.expect(try s.held(RangeElementContract.value, on: slider), 1, within: 1e-9, "the thumb traveled to it")
                s.expect(try s.held(RangeElementContract.value, on: beside), 1, within: 1e-9,
                         "and the thumb beside it, which shows the same state")
                s.turn()
                s.expect(heard.values, [], "no frame of the movement was heard as the user's")
            },
            ConformanceCase("Slider.aValueOnItsWayIsReadAsItsThumbShowsIt", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                // A third is no whole number of any toolkit's steps: what is read is the tree's own number.
                let level = State(wrappedValue: 1.0 / 3)
                let (read, sent) = (Received<Double>(), Received<Bool>())
                s.start(clock: clock) {
                    VStack {
                        Slider(level.projectedValue)
                            // What the thumb shows, read by its key: where it stands, on its way too.
                            .samples(\.value) { read.values.append($0) }
                            .id("slider")
                        Button("Full") {
                            let run = try level.projectedValue.motionChannel?.move(
                                to: 1, .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(run != nil)
                        }
                        .id("full")
                    }
                }

                s.settle { !read.values.isEmpty }
                s.expect(read.values.first ?? -1, 1.0 / 3, within: 0, "a reading begins with where the thumb stands at rest, the tree's own number")

                try s.perform(.activate, on: s.element("full"))
                s.settle { !sent.values.isEmpty }
                s.expect(level.wrappedValue, 1, "the state holds the destination as the movement is sent")
                s.frames(of: clock, until: 1_000)
                s.settle { (read.values.last ?? 0) > 0.999 }
                s.expect(read.values.last ?? -1, 1, within: 1e-6, "the last reading is where the thumb came to rest")
                s.expect(read.values.count > 3, true, "its way was read on the frames that showed it: \(read.values)")
                s.expect(read.values == read.values.sorted(), true, "in the order shown")
            },
            ConformanceCase("Slider.aValueTheControlLimitsOrTheHandSetsIsReadAsItShows", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self),
            ]) { s in
                let (over, own) = (Received<Double>(), Received<Double>())
                s.start {
                    VStack {
                        // Past its range, the thumb stands at its end; with no state, the hand's move is the thumb's alone.
                        Slider(15).minimum(0).maximum(10).samples(\.value) { over.values.append($0) }.id("over")
                        Slider(0.25).samples(\.value) { own.values.append($0) }.id("own")
                    }
                }

                s.settle { !over.values.isEmpty && !own.values.isEmpty }
                s.expect(over.values.last ?? -1, 10, within: 1e-9, "read where the thumb stands: at its end, not where it was sent")
                s.expect(own.values.last ?? -1, 0.25, within: 1e-6, "a reading begins with where the thumb stands")

                try s.perform(.slide(to: 0.75), on: s.element("own"))
                s.settle { (own.values.last ?? 0) > 0.7 }
                s.expect(own.values.last ?? -1, 0.75, within: 1e-6, "where the hand left the thumb, which no state holds")
            },
            ConformanceCase("Stepper.aValueTheControlLimitsOrTheHandSetsIsReadAsItShows", proves: [
                VerdictSubject(RangeElementContract.value, on: StepperContract.self),
            ]) { s in
                let (over, own) = (Received<Double>(), Received<Double>())
                s.start {
                    VStack {
                        // Past its range, the stepper stands at its end; with no state, a step is the stepper's alone.
                        Stepper(25).minimum(0).maximum(20).step(1).samples(\.value) { over.values.append($0) }.id("over")
                        Stepper(3).minimum(0).maximum(20).step(1).samples(\.value) { own.values.append($0) }.id("own")
                    }
                }

                s.settle { !over.values.isEmpty && !own.values.isEmpty }
                s.expect(over.values.last ?? -1, 20, within: 1e-9, "read where the stepper stands: at its end, not where it was sent")
                s.expect(own.values.last ?? -1, 3, within: 1e-9, "a reading begins with the value the stepper shows")

                try s.perform(.step(up: true), on: s.element("own"))
                s.settle { (own.values.last ?? 0) > 3.5 }
                s.expect(own.values.last ?? -1, 4, within: 1e-9, "the step the user made, which no state holds")
            },
            ConformanceCase("Slider.aThumbOnAnAxisOfParametersIsThatAxis", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.valueChanged, on: SliderContract.self),
            ], needs: [
                VerdictSubject(LayoutContract.parameters), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let clock = DriverClock()
                let lens = State(wrappedValue: Lens(turn: 1, zoom: 2))
                let moves = Received<Double>()
                s.start(clock: clock) {
                    VStack {
                        Layout([1], parameters: lens.projectedValue) { Text("\($0)") } placements: { _, _ in
                            [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
                        }
                        .width(100).height(60)
                        Slider(lens.projectedValue.zoom).minimum(0).maximum(4)
                            .onValueChanged { moves.values.append($0) }.id("thumb")
                        Button("Near") { lens.wrappedValue.zoom = 4 }.id("near")
                    }
                }
                let thumb = try s.element("thumb")
                s.expect(try s.held(RangeElementContract.value, on: thumb), 2, within: 1e-9, "the thumb stands at the field")

                try s.perform(.slide(to: 3), on: thumb)
                s.settle { lens.wrappedValue.zoom == 3 }
                s.expect(lens.wrappedValue, Lens(turn: 1, zoom: 3), "the user's move landed in that field alone")
                s.expect(moves.values, [3], "and the handler heard it once")

                try s.perform(.activate, on: s.element("near"))
                s.frames(of: clock, until: 2_000)
                s.expect(try s.held(RangeElementContract.value, on: thumb), 4, within: 1e-9,
                         "a write of the field traveled to the thumb")
                s.expect(lens.wrappedValue.turn, 1, "the other number stands")
                s.turn()
                s.expect(moves.values, [3], "and the program's write was heard by nobody")
            },
            ConformanceCase("Slider.aUsersMoveTakesTheMovementAndIsHeard", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self),
                VerdictSubject(RangeElementContract.valueChanged, on: SliderContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: TextContract.self)]) { s in
                let level = State(wrappedValue: 0.0)
                let moves = Received<Double>()
                s.start {
                    VStack {
                        Text("level \(level.wrappedValue)").id("label")
                        Slider(level.projectedValue).onValueChanged { moves.values.append($0) }.id("slider")
                    }
                }
                let slider = try s.element("slider")

                try s.perform(.slide(to: 0.75), on: slider)
                s.settle { level.wrappedValue == 0.75 }

                s.expect(level.wrappedValue, 0.75, within: 1e-9, "the channel took the thumb's value")
                s.expect(moves.values, [0.75], "and the handler heard it once")
                s.expect(try s.held(TextElementContract.text, on: s.element("label")), "level 0.75")
                s.expect(try s.held(RangeElementContract.value, on: slider), 0.75, within: 1e-9,
                         "the render left the thumb where the hand put it")
            },
            ConformanceCase("Slider.aValueOutsideItsRangeStandsAtTheNearestEnd", proves: [
                VerdictSubject(RangeElementContract.value, on: SliderContract.self), VerdictSubject(RangeElementContract.minimum, on: SliderContract.self), VerdictSubject(RangeElementContract.maximum, on: SliderContract.self),
            ]) { s in
                s.start {
                    VStack {
                        Slider(15).minimum(0).maximum(10).id("over")
                        Slider(-5).minimum(0).maximum(10).id("under")
                    }
                }

                s.expect(try s.held(RangeElementContract.value, on: s.element("over")), 10, within: 1e-9)
                s.expect(try s.held(RangeElementContract.value, on: s.element("under")), 0, within: 1e-9)
            },
            MemberCases.holds(RangeElementContract.minimum, on: "Slider", 0, then: -10),
            MemberCases.holds(RangeElementContract.maximum, on: "Slider", 1, then: 100),
            ConformanceCase("Stepper.typedWordsThatSayNoNumberLeaveTheNumber", proves: [
                VerdictSubject(RangeElementContract.value, on: StepperContract.self), VerdictSubject(RangeElementContract.valueChanged, on: StepperContract.self), VerdictSubject(RangeElementContract.maximum, on: StepperContract.self),
            ]) { s in
                let count = State(wrappedValue: 4.0)
                let heard = Received<Double>()
                s.start {
                    VStack {
                        Stepper(count.projectedValue).minimum(2).maximum(10).step(1)
                            .onValueChanged { heard.values.append($0) }.id("stepper")
                    }
                }
                let stepper = try s.element("stepper")

                for words in ["", "  ", "abc", "5x"] {
                    try s.perform(.enterWords(words), on: stepper)
                    s.turn()
                    s.expect(count.wrappedValue, 4, "'\(words)' left the number")
                    s.expect(try s.held(RangeElementContract.value, on: stepper), 4)
                }
                s.expect(heard.values, [], "words that say no number are heard by nobody")

                try s.perform(.enterWords("20"), on: stepper)
                s.settle { count.wrappedValue == 10 }
                s.expect(count.wrappedValue, 10, "a number typed past an end stands at that end")
                s.expect(heard.values, [10])
            },
            ConformanceCase("Stepper.aStepPastAnEndStaysThereUnheard", proves: [
                VerdictSubject(RangeElementContract.value, on: StepperContract.self), VerdictSubject(RangeElementContract.minimum, on: StepperContract.self), VerdictSubject(RangeElementContract.valueChanged, on: StepperContract.self),
            ]) { s in
                let count = State(wrappedValue: 0.0)
                let heard = Received<Double>()
                s.start {
                    VStack {
                        Stepper(count.projectedValue).minimum(0).maximum(10).step(1)
                            .onValueChanged { heard.values.append($0) }.id("stepper")
                    }
                }
                let stepper = try s.element("stepper")

                try s.perform(.step(up: false), on: stepper)
                s.turn()
                s.expect(count.wrappedValue, 0, "no lower than its minimum")
                s.expect(try s.held(RangeElementContract.value, on: stepper), 0)
                s.expect(heard.values, [], "a step that moved nothing heard by nobody")
            },
            ConformanceCase("Stepper.aRangeWidenedOverItsValueShowsIt", proves: [
                VerdictSubject(RangeElementContract.value, on: StepperContract.self), VerdictSubject(RangeElementContract.maximum, on: StepperContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let top = State(wrappedValue: 10.0)
                let level = State(wrappedValue: 15.0)
                s.start {
                    VStack {
                        Stepper(level.projectedValue).minimum(0).maximum(top.wrappedValue).step(1).id("control")
                        Button("Widen") { top.wrappedValue = 20 }.id("widen")
                    }
                }
                let control = try s.element("control")
                try s.settle { try s.held(RangeElementContract.value, on: control) == 10 }

                try s.perform(.activate, on: s.element("widen"))
                try s.settle { try s.held(RangeElementContract.maximum, on: control) == 20 }
                try s.settle { try s.held(RangeElementContract.value, on: control) == 15 }
                s.expect(try s.held(RangeElementContract.value, on: control), 15, "the value its state holds, no longer at an end")
                s.expect(level.wrappedValue, 15)
            },
            ConformanceCase("Stepper.aRangeMovedPastItsValueTakesTheValueWrittenWithIt", proves: [
                VerdictSubject(RangeElementContract.value, on: StepperContract.self), VerdictSubject(RangeElementContract.minimum, on: StepperContract.self), VerdictSubject(RangeElementContract.maximum, on: StepperContract.self),
                VerdictSubject(RangeElementContract.valueChanged, on: StepperContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let range = State(wrappedValue: 0.0...10.0)
                let count = State(wrappedValue: 4.0)
                let heard = Received<Double>()
                s.start {
                    VStack {
                        Stepper(count.projectedValue).minimum(range.wrappedValue.lowerBound)
                            .maximum(range.wrappedValue.upperBound).step(1)
                            .onValueChanged { heard.values.append($0) }.id("stepper")
                        Button("Up") {
                            range.wrappedValue = 20...30
                            count.wrappedValue = 25
                        }.id("up")
                        Button("Down") {
                            range.wrappedValue = -30 ... -20
                            count.wrappedValue = -25
                        }.id("down")
                    }
                }
                let stepper = try s.element("stepper")

                try s.perform(.activate, on: s.element("up"))
                try s.settle { try s.held(RangeElementContract.minimum, on: stepper) == 20 }
                // The state's write travels to the control, standing at the range's end on its way.
                try s.settle { try s.held(RangeElementContract.value, on: stepper) == 25 }
                s.expect(try s.held(RangeElementContract.value, on: stepper), 25, "wholly above the value")
                try s.perform(.activate, on: s.element("down"))
                try s.settle { try s.held(RangeElementContract.maximum, on: stepper) == -20 }
                // The state's write travels to the control, standing at the range's end on its way.
                try s.settle { try s.held(RangeElementContract.value, on: stepper) == -25 }
                s.expect(try s.held(RangeElementContract.value, on: stepper), -25, "wholly below the value")
                s.expect(count.wrappedValue, -25)
                s.turn()
                s.expect(heard.values, [], "the program's writes are heard by nobody")
            },
            MemberCases.holds(RangeElementContract.minimum, on: "Stepper", 0, then: -5, with: [Write(RangeElementContract.value, 2)]),
            MemberCases.holds(RangeElementContract.maximum, on: "Stepper", 10, then: 20, with: [Write(RangeElementContract.value, 2)]),
        ] + StepperFamily.written.proving(RangeElementContract.self)
    }
}

/// Two numbers a layout is placed by, the second of them shown by a slider of its own.
private struct Lens: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Lens, Double>] { [\.turn, \.zoom] }
}
