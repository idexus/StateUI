// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ScrollViewContract` on a host: its content takes its width down and its own width across; an offset the tree
/// writes moves it within reach, heard by nobody; the user's scroll lands on the state on the display's frame, heard
/// each way it goes, and rests once; its bars show as the tree says.
@_spi(Host) public enum ScrollViewFamily: ConformanceFamily {
    public static let name = "ScrollView"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("ScrollView"),
            ConformanceCase("scrollingDownItsContentTakesItsWidth", proves: [
                VerdictSubject(ScrollViewContract.orientations),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                                .hearsLayoutFrame { frames.values.append($0) }
                        }
                        .orientations(.vertical)
                        .width(200).height(100)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                s.settle { frames.values.last.map(ViewFrameReport.size) == [200, 2000] }
                s.expect(frames.values.last.map(ViewFrameReport.size), [200, 2000], "the scroller's width, its own height")
            },
            ConformanceCase("scrollingAcrossItsContentKeepsItsOwnWidth", proves: [
                VerdictSubject(ScrollViewContract.orientations),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .width(3000)
                                .height(40)
                                .hearsLayoutFrame { frames.values.append($0) }
                        }
                        .orientations(.horizontal)
                        .width(200).height(100)
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                s.settle { frames.values.last.map(ViewFrameReport.size)?.first == 3000 }
                s.expect(frames.values.last.map(ViewFrameReport.size)?.first, 3000, "its own width across")
            },
            ConformanceCase("aKeyedTargetKeepsItsDestinationAfterScrolling", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ]) { s in
                let offset = State(wrappedValue: Point.zero)
                let frames = Received<FrameSet<Int>>()
                s.start(reducesMotion: true) {
                    VStack {
                        ScrollView {
                            VStack {
                                Rectangle().height(300)
                                Rectangle().height(40).frameKey(1)
                                Rectangle().height(600)
                            }.spacing(0)
                        }
                        .scrollOffset(offset.projectedValue)
                        .onFramesChanged(for: Int.self) { frames.values.append($0) }
                        .width(200).height(160).id("scroller")
                    }.alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")
                s.settle { frames.values.last?[1] != nil }
                let end = frames.values.last?.scrollOffset(for: 1, alignment: .start, inset: 10)
                s.expect(end, Point(x: 0, y: 290))
                guard let end else { return }
                offset.wrappedValue = end
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == end && frames.values.last?[1]?.y == 10 }
                s.expect(frames.values.last?[1]?.y, 10)
                s.expect(frames.values.last?.scrollOffset(for: 1, alignment: .start, inset: 10), end)
                s.expect(frames.values.last?.scrollOffset(for: 1), end)
            },
            ConformanceCase("aRightToLeftTargetAlignsItsLeadingEdgeOnTheRight", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ], needs: [VerdictSubject(VisualElementContract.layoutDirection, on: ScrollViewContract.self)]) { s in
                let offset = State(wrappedValue: Point.zero)
                let frames = Received<FrameSet<Int>>()
                s.start(reducesMotion: true) {
                    VStack {
                        ScrollView {
                            HStack {
                                Rectangle().width(140)
                                Rectangle().width(40).frameKey(1)
                                Rectangle().width(140)
                            }.spacing(0).height(40)
                        }
                        .orientations(.horizontal)
                        .layoutDirection(.rightToLeft)
                        .scrollOffset(offset.projectedValue)
                        .onFramesChanged(for: Int.self) { frames.values.append($0) }
                        .width(100).height(80).id("scroller")
                    }.alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")
                s.settle { frames.values.last?[1] != nil }
                offset.wrappedValue = Point(x: 100, y: 0)
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller)?.x == 100
                    && frames.values.last?[1]?.x == 40 }
                let measured = frames.values.last
                s.expect(measured?[1]?.x, 40, within: 0.5)
                let start = measured?.scrollOffset(for: 1, alignment: .start, inset: 8)
                s.expect(start?.x, 88, within: 0.5)
                s.expect(measured?.scrollOffset(for: 1, alignment: .end, inset: 8)?.x, 132, within: 0.5)
                s.expect(measured?.scrollOffset(for: 1, alignment: .center)?.x, 110, within: 0.5)
                s.expect(measured?.scrollOffset(for: 1)?.x, 100, within: 0.5)
                guard let start else { return }
                offset.wrappedValue = start
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller)?.x == 88
                    && frames.values.last?[1]?.x == 52 }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller)?.x, 88, within: 0.5)
                s.expect(frames.values.last?[1]?.x, 52, within: 0.5)
                s.expect(frames.values.last?.scrollOffset(for: 1, alignment: .start, inset: 8)?.x, 88, within: 0.5)
            },
            ConformanceCase("anOffsetTheTreeWritesMovesItWithinReach", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                s.start(reducesMotion: true) {
                    VStack {
                        Button("Down") { offset.wrappedValue = Point(x: 0, y: 300) }.id("down")
                        Button("Past") { offset.wrappedValue = Point(x: 0, y: 5000) }.id("past")
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                        }
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(500).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")

                try s.perform(.activate, on: s.element("down"))
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 300) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 300))

                try s.perform(.activate, on: s.element("past"))
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 1500) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 1500), "no further than its end")
            },
            ConformanceCase("contentGrownPastItsEndMovesItNowhere", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ]) { s in
                let (tall, offset) = (State(wrappedValue: 2000.0), State(wrappedValue: Point(x: 0, y: 0)))
                s.start(reducesMotion: true) {
                    VStack {
                        ScrollView { Rectangle().fill(.red).height(tall.wrappedValue).id("rows") }
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(500).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")
                offset.wrappedValue = Point(x: 0, y: 1500)
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 1500) }

                tall.wrappedValue = 2600
                try s.settle { try abs(s.place(of: s.element("rows")).height - 2600) < 1 }
                s.turn()
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 1500),
                         "where it stood, the new rows below it")
            },
            ConformanceCase("anOffsetSentPastItsEndIsReadAtItsEnd", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                let shown = State(wrappedValue: Point(x: -1, y: -1))
                s.start(reducesMotion: true) {
                    VStack {
                        Button("Past") { offset.wrappedValue = Point(x: 0, y: 5000) }.id("past")
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                        }
                            .scrollOffset(offset.projectedValue)
                            // What the scroller shows, read by its key: its own offset, within its reach.
                            .samples(\.scrollOffset, into: shown.projectedValue)
                            .width(200).height(500).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }

                s.settle { shown.wrappedValue == Point(x: 0, y: 0) }
                s.expect(shown.wrappedValue, Point(x: 0, y: 0), "a reading begins with where the scroller stands at rest")

                try s.perform(.activate, on: s.element("past"))
                s.settle { shown.wrappedValue == Point(x: 0, y: 1500) }
                s.expect(shown.wrappedValue, Point(x: 0, y: 1500), "read where the scroller stands, no further than its end")
                s.expect(offset.wrappedValue, Point(x: 0, y: 5000), "the state keeps where it was sent")
            },
            ConformanceCase("anOffsetSentThroughItsStatesChannelScrollsIt", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = DriverClock()
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                let (sent, ended, cut) = (Received<Bool>(), Received<MotionResult>(), Received<String>())
                s.start(clock: clock) {
                    VStack {
                        Button("Down", policy: .ignoreWhileRunning) {
                            // The channel is there while the scroller shows the state.
                            let run = try offset.projectedValue.motionChannel?.move(
                                to: Point(x: 0, y: 300), .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(run != nil)
                            // A wait cut short is said: a cancelled run would else look like one never answered.
                            guard let run else { return }
                            do { ended.values.append(try await run.result()) } catch { cut.values.append("\(error)") }
                        }
                        .id("down")
                        ScrollView { Rectangle().fill(.red).height(2000) }
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(300).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")

                try s.perform(.activate, on: s.element("down"))
                s.settle { !sent.values.isEmpty }
                s.expect(sent.values, [true], "a scroller showing the state opens its channel")
                s.expect(offset.wrappedValue, Point(x: 0, y: 300), "the state holds the destination as the movement is sent")
                s.turn()
                s.expect(ended.values, [], "under way until its frames ran, never at the destination at once")
                s.frames(of: clock, until: 1_000)
                s.settle { !ended.values.isEmpty || !cut.values.isEmpty }

                s.turn()
                s.expect(cut.values, [], "the wait for its result was cut short")
                s.expect(ended.values, [.reached], "the movement arrived")
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 300) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 300))
            },
            ConformanceCase("theUsersScrollLandsOnTheFrameAndRestsOnce", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset), VerdictSubject(ScrollViewContract.scrollStopped),
            ]) { s in
                let clock = DriverClock()
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                let rests = Received<Int>()
                s.start(clock: clock) {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                        }
                            .scrollOffset(offset.projectedValue)
                            .onScrollStopped { rests.values.append(1) }
                            .width(200).height(500).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")

                try s.perform(.scroll(to: Point(x: 0, y: 200)), on: scroller)
                s.turn()
                s.frames(of: clock, until: 400)

                s.expect(offset.wrappedValue, Point(x: 0, y: 200), "on the state, where it went")
                s.expect(rests.values, [1], "at rest once")
            },
            ConformanceCase("theUsersScrollAcrossLandsOnTheState", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset), VerdictSubject(ScrollViewContract.orientations),
            ]) { s in
                let clock = DriverClock()
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                s.start(clock: clock) {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .width(3000)
                                .height(40)
                        }
                            .orientations(.horizontal)
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(100).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")

                try s.perform(.scroll(to: Point(x: 300, y: 0)), on: scroller)
                s.turn()
                s.frames(of: clock, until: 400)

                s.expect(offset.wrappedValue, Point(x: 300, y: 0))
            },
            ConformanceCase("aUsersScrollWithNoStateIsReadBeforeItsRestIsHeard", proves: [
                VerdictSubject(ScrollViewContract.scrollOffset), VerdictSubject(ScrollViewContract.scrollStopped),
            ]) { s in
                let clock = DriverClock()
                let (shown, atRest) = (Received<Point>(), Received<Point>())
                s.start(clock: clock) {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                        }
                            // No state carries the offset: it is the scroller's own, read by its key.
                            .samples(\.scrollOffset) { shown.values.append($0) }
                            .onScrollStopped { atRest.values.append(shown.values.last ?? Point(x: -1, y: -1)) }
                            .width(200).height(500).id("scroller")
                    }
                    .alignment(horizontal: .start, vertical: .top)
                }
                let scroller = try s.element("scroller")

                s.settle { !shown.values.isEmpty }
                s.expect(shown.values.last, Point(x: 0, y: 0), "a reading begins with where the scroller stands")

                try s.perform(.scroll(to: Point(x: 0, y: 200)), on: scroller)
                s.turn()
                s.frames(of: clock, until: 400)

                s.expect(shown.values.last, Point(x: 0, y: 200), "where the hand left it, which no state holds")
                s.expect(atRest.values, [Point(x: 0, y: 200)], "its last reading was taken before its rest was heard")
            },
            MemberCases.holds(ScrollViewContract.verticalScrollIndicator, on: "ScrollView", .visible, then: .never),
            MemberCases.holds(ScrollViewContract.horizontalScrollIndicator, on: "ScrollView", .visible, then: .never,
                          with: [Write(ScrollViewContract.orientations, Orientations.horizontal)]),
        ]
    }
}
