// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ScrollViewContract` on a host: its content takes its width down and its own width across; an offset the tree
/// writes moves it within reach, heard by nobody; the user's scroll lands on the state on the display's frame, heard
/// each way it goes, and rests once; its bars show as the tree says.
@_spi(Host) public enum ScrollViewTests: ConformanceFamily {
    public static let name = "ScrollView"

    public static var cases: [ConformanceCase] {
        [
            Aspects.standsAlone("ScrollView"),
            ConformanceCase("scrollingDownItsContentTakesItsWidth", proves: [
                Covered(ScrollViewContract.axes),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                                .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                        }
                        .axes(.vertical)
                        .width(200).height(100)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(FrameReport.size) == [200, 2000] }
                s.expect(frames.values.last.map(FrameReport.size), [200, 2000], "the scroller's width, its own height")
            },
            ConformanceCase("scrollingAcrossItsContentKeepsItsOwnWidth", proves: [
                Covered(ScrollViewContract.axes),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .width(3000)
                                .height(40)
                                .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                        }
                        .axes(.horizontal)
                        .width(200).height(100)
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(FrameReport.size)?.first == 3000 }
                s.expect(frames.values.last.map(FrameReport.size)?.first, 3000, "its own width across")
            },
            ConformanceCase("anOffsetTheTreeWritesMovesItWithinReach", proves: [
                Covered(ScrollViewContract.scrollOffset),
            ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                s.start(reducesMotion: true) {
                    VStack {
                        Button("Down").onClicked { offset.wrappedValue = Point(x: 0, y: 300) }.id("down")
                        Button("Past").onClicked { offset.wrappedValue = Point(x: 0, y: 5000) }.id("past")
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .height(2000)
                        }
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(500).id("scroller")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let scroller = try s.element("scroller")

                try s.perform(.activate, on: s.element("down"))
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 300) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 300))

                try s.perform(.activate, on: s.element("past"))
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 1500) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 1500), "no further than its end")
            },
            ConformanceCase("anOffsetSentThroughItsAimScrollsItsState", proves: [
                Covered(ScrollViewContract.scrollOffset),
            ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let clock = TestClock()
                let (bound, loose) = (Aim(ScrollView.self), Aim(ScrollView.self))
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                let (sent, ended) = (Received<Bool>(), Received<MotionResult>())
                s.start(clock: clock) {
                    VStack {
                        Button("Down").onClicked(policy: .ignoreWhileRunning) {
                            // A scroller no offset is bound to has nothing a movement could move.
                            ended.values.append(try await loose.move(\.scrollOffset, to: Point(x: 0, y: 300)).result())
                            let run = try bound.move(
                                \.scrollOffset, to: Point(x: 0, y: 300), .eased(.milliseconds(300), curve: .linear))
                            sent.values.append(true)
                            ended.values.append(try await run.result())
                        }
                        .id("down")
                        ScrollView { Rectangle().fill(.red).height(2000) }
                            .scrollOffset(offset.projectedValue)
                            .aim(bound)
                            .width(200).height(300).id("scroller")
                        ScrollView { Rectangle().fill(.blue).height(2000) }
                            .aim(loose)
                            .width(200).height(100).id("loose")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let scroller = try s.element("scroller")

                try s.perform(.activate, on: s.element("down"))
                s.settle { !sent.values.isEmpty }
                s.expect(offset.wrappedValue, Point(x: 0, y: 300), "the state holds the destination as the movement is sent")
                s.frames(of: clock, until: 1_000)
                s.settle { ended.values.count == 2 }

                s.expect(ended.values, [.notStarted(.noReceiver), .reached(.animated)],
                         "nothing behind the loose scroller; the bound one's movement is its state's, and arrived")
                try s.settle { try s.held(ScrollViewContract.scrollOffset, on: scroller) == Point(x: 0, y: 300) }
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: scroller), Point(x: 0, y: 300))
                s.expect(try s.held(ScrollViewContract.scrollOffset, on: s.element("loose")), Point(x: 0, y: 0),
                         "the loose scroller stands where it stood")
            },
            ConformanceCase("theUsersScrollLandsOnTheFrameAndRestsOnce", proves: [
                Covered(ScrollViewContract.scrollOffset), Covered(ScrollViewContract.scrollStopped),
            ]) { s in
                let clock = TestClock()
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
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let scroller = try s.element("scroller")

                try s.perform(.scroll(to: Point(x: 0, y: 200)), on: scroller)
                s.turn()
                s.frames(of: clock, until: 400)

                s.expect(offset.wrappedValue, Point(x: 0, y: 200), "on the state, where it went")
                s.expect(rests.values, [1], "at rest once")
            },
            ConformanceCase("theUsersScrollAcrossLandsOnTheState", proves: [
                Covered(ScrollViewContract.scrollOffset), Covered(ScrollViewContract.axes),
            ]) { s in
                let clock = TestClock()
                let offset = State(wrappedValue: Point(x: 0, y: 0))
                s.start(clock: clock) {
                    VStack {
                        ScrollView {
                            Rectangle()
                                .fill(.red)
                                .width(3000)
                                .height(40)
                        }
                            .axes(.horizontal)
                            .scrollOffset(offset.projectedValue)
                            .width(200).height(100).id("scroller")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let scroller = try s.element("scroller")

                try s.perform(.scroll(to: Point(x: 300, y: 0)), on: scroller)
                s.turn()
                s.frames(of: clock, until: 400)

                s.expect(offset.wrappedValue, Point(x: 300, y: 0))
            },
            Aspects.holds(ScrollViewContract.verticalScrollIndicator, on: "ScrollView", .visible, then: .never),
            Aspects.holds(ScrollViewContract.horizontalScrollIndicator, on: "ScrollView", .visible, then: .never,
                          with: [Write(ScrollViewContract.axes, ScrollAxes.horizontal)]),
        ]
    }
}
