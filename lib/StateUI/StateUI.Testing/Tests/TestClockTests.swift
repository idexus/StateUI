// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@testable import StateUITesting
import XCTest

/// A window a test's clock winds: its page mounts at the clock's time, an act is sent with no waiting, and a
/// movement travels only as far as the test advances the clock.
@MainActor
final class TestClockTests: XCTestCase {
    func testTicksDoNotDriftApart() async throws {
        let clock = TestClock()
        var times: [Duration] = []
        let ticker = Ticker(every: .milliseconds(25), limit: 12) {
            times.append(clock.now)
            try? await clock.sleep(for: .milliseconds(5))
        }
        let window = try await TestWindow(clock: clock) {
            Button("Start") { ticker.start() }.accessibilityIdentifier("start")
        }
        try window.element("start").send(.activate)
        try await clock.advance(by: .milliseconds(299), step: .milliseconds(200))
        XCTAssertEqual(times, (1...11).map { Duration.milliseconds(25 * $0) })
        try await clock.advance(by: .milliseconds(1))
        XCTAssertEqual(times.last, .milliseconds(300))
        XCTAssertTrue(ticker.isFinished)
        try await window.close()
    }

    func testRestartLeavesOnlyTheNewDeadlineAndCloseCancelsIt() async throws {
        let clock = TestClock()
        let ticker = Ticker(every: .milliseconds(50))
        let window = try await TestWindow(clock: clock) {
            Button("Restart") { ticker.reset(); ticker.start() }.accessibilityIdentifier("restart")
        }
        let restart = try window.element("restart")
        try restart.send(.activate)
        try await clock.advance(by: .milliseconds(30))
        try restart.send(.activate)
        try await clock.advance(by: .milliseconds(49))
        XCTAssertEqual(ticker.ticks, 0)
        try await clock.advance(by: .milliseconds(1))
        XCTAssertEqual(ticker.ticks, 1)
        try await window.close()
        let next = try await TestWindow(clock: clock) { Text("Next") }
        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(ticker.ticks, 1)
        XCTAssertFalse(ticker.isRunning)
        try await next.close()
    }

    func testDebounceUsesTheClockAndNewInputWinsBeforeTheDeadline() async throws {
        let clock = TestClock()
        var queries: [String] = []
        let window = try await TestWindow(clock: clock) { DelayedQuery { queries.append($0) } }
        let query = try window.element("query")
        try query.send(.type("Lo"))
        try await window.flush()
        try await clock.advance(by: .milliseconds(299), step: .milliseconds(299))
        XCTAssertTrue(queries.isEmpty)
        try query.send(.type("London"))
        try await clock.advance(by: .milliseconds(1))
        XCTAssertTrue(queries.isEmpty)
        try await clock.advance(by: .milliseconds(298), step: .milliseconds(298))
        XCTAssertTrue(queries.isEmpty)
        try await clock.advance(by: .milliseconds(1))
        XCTAssertEqual(queries, ["London"])
        try query.send(.type("Gone"))
        try await window.flush()
        try await window.close()
        XCTAssertEqual(queries, ["London"])
    }

    /// A sleeper the clock woke runs again in its own time: the flush after it waits for that, however many turns
    /// pass meanwhile.
    /// Design: docs/design/host/testing.md#a-wake-still-landing
    func testAFlushWaitsForASleeperTheClockWokeToRunAgain() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { Text("page") }
        clock.wakesPending += 1
        var flushed = false
        let flushing = Task { @MainActor in
            try await window.flush()
            flushed = true
        }
        for _ in 0..<200 { await Task.yield() }
        XCTAssertFalse(flushed, "the flush ended while a sleeper the clock woke had yet to run again")
        clock.wakesPending -= 1
        try await flushing.value
        XCTAssertTrue(flushed)
        try await window.close()
    }

    /// Every sleeper the clock woke has run again as its advance returns - one woken at its deadline, one a later
    /// input cancelled.
    func testNoWakeIsLeftLandingAsAnAdvanceReturns() async throws {
        let clock = TestClock()
        var queries: [String] = []
        let window = try await TestWindow(clock: clock) { DelayedQuery { queries.append($0) } }
        let query = try window.element("query")
        try query.send(.type("Lo"))
        try query.send(.type("London"))
        try await clock.advance(by: .milliseconds(300), step: .milliseconds(300))
        XCTAssertEqual(queries, ["London"])
        XCTAssertEqual(clock.wakesPending, 0)
        try await window.close()
    }

    /// The page stands, and no time passed mounting it.
    func testAWindowWithAClockMountsMovingNoTime() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        XCTAssertEqual(clock.now, .zero)
        XCTAssertEqual(try window.element("fade.box").value(VisualElementContract.opacity), 1)
        try await window.close()
    }

    /// A movement of 200 milliseconds: sent and flushed it stands where it began; half the time on it is half-way;
    /// the rest lands it, and its handler hears it reached.
    func testAMovementTravelsOnlyAsTheClockAdvances() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }
        let box = try window.element("fade.box")

        try window.element("fade.go").send(.activate)
        try await window.flush()
        try await window.flush()
        XCTAssertEqual(clock.now, .zero, "a flush moves no time")
        XCTAssertEqual(try box.value(VisualElementContract.opacity), 1, "begun, and standing where it began")

        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try XCTUnwrap(box.value(VisualElementContract.opacity)), 0.5, accuracy: 0.001)
        XCTAssertEqual(try window.element("fade.said").value(TextElementContract.text), "moving")

        try await clock.advance(by: .milliseconds(100))
        XCTAssertEqual(try box.value(VisualElementContract.opacity), 0)
        XCTAssertEqual(try window.element("fade.said").value(TextElementContract.text), "reached")
        XCTAssertEqual(clock.now, .milliseconds(200))
        try await window.close()
    }

    /// A view's frame travels with its values: a changed width and margin stand where they began at the flush, are
    /// on their way after a frame, and stand where they go once the clock has run them out.
    func testAFrameTravelsWithItsWidthAndMarginAsTheClockAdvances() async throws {
        let start = State(wrappedValue: 0.0)
        let width = State(wrappedValue: 80.0)
        let clock = TestClock()
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), clock: clock) {
            VStack {
                Text("Moved").width(width.wrappedValue).height(40).accessibilityIdentifier("moved")
                    .margin(start: start.wrappedValue, top: 0, end: 0, bottom: 0)
            }
        }
        let moved = try window.element("moved")
        XCTAssertEqual(try moved.frame(), Rect(x: 60, y: 0, width: 80, height: 40))
        start.wrappedValue = 100
        width.wrappedValue = 40
        try await window.flush()
        XCTAssertEqual(try moved.frame(), Rect(x: 60, y: 0, width: 80, height: 40), "a flush moves no time")
        try await clock.advance(by: .milliseconds(50))
        let between = try moved.frame()
        XCTAssertTrue(between.x > 60 && between.x < 130 && between.width < 80 && between.width > 40, "\(between)")
        try await clock.advance(by: .seconds(2))
        XCTAssertEqual(try moved.frame(), Rect(x: 130, y: 0, width: 40, height: 40))
        try await window.close()
    }

    /// A child a change moves within its stack travels there as a host's does: it stands where it stood at the flush,
    /// is on its way after a frame, and stands at its new place once the clock has run the motion out.
    func testAChildMovedInItsStackTravelsAsTheClockAdvances() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let clock = TestClock()
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), clock: clock) {
            VStack {
                ForEach(order.wrappedValue, id: \.self) { name in
                    Text(name).width(200).height(40).accessibilityIdentifier(name)
                }
            }
        }
        let moved = try window.element("c")
        XCTAssertEqual(try moved.frame(), Rect(x: 0, y: 80, width: 200, height: 40))
        order.wrappedValue = ["c", "a", "b"]
        try await window.flush()
        XCTAssertEqual(try moved.frame(), Rect(x: 0, y: 80, width: 200, height: 40), "a flush moves no time")
        try await clock.advance(by: .milliseconds(50))
        let between = try moved.frame().y
        XCTAssertTrue(between > 0 && between < 80, "\(between)")
        try await clock.advance(by: .seconds(2))
        XCTAssertEqual(try moved.frame(), Rect(x: 0, y: 0, width: 200, height: 40))
        try await window.close()
    }

    /// What a moving child holds moves with it: half-way, the words in it stand where its corner stands.
    func testWhatAMovingChildHoldsMovesWithIt() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let clock = TestClock()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200))),
                                          clock: clock) { ThreeRows(order: order.wrappedValue) }
        order.wrappedValue = ["c", "a", "b"]
        try await window.flush()
        try await clock.advance(by: .milliseconds(50))
        let row = try window.element("c").frame()
        XCTAssertTrue(row.y > 0 && row.y < 80, "\(row)")
        XCTAssertEqual(try window.element("c.words").frame(), Rect(x: row.x + 80, y: row.y, width: 40, height: 40))
        try await window.close()
    }

    /// Under no law a moved child stands at its new place at the flush, and so does one a resize moves, whatever
    /// the law: what a change of the room gives arrives.
    func testAChildArrivesUnderNoLawAndInAResizedRoom() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let still = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200))),
                                         motionLaw: .none, clock: TestClock()) { ThreeRows(order: order.wrappedValue) }
        order.wrappedValue = ["c", "a", "b"]
        try await still.flush()
        XCTAssertEqual(try still.element("c").frame().y, 0)
        try await still.close()

        let resized = try await TestWindow(
            configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200))), clock: TestClock()
        ) { ThreeRows(order: ["a", "b", "c"]) }
        XCTAssertEqual(try resized.element("c.words").frame().x, 80)
        try await resized.resize(to: Size(width: 300, height: 200))
        XCTAssertEqual(try resized.element("c.words").frame(), Rect(x: 130, y: 80, width: 40, height: 40))
        try await resized.close()
    }

    /// A child given its first place stands there at once, while the children it moved travel on.
    func testAChildAddedStandsAtItsFirstPlace() async throws {
        let order = State(wrappedValue: ["a", "b"])
        let clock = TestClock()
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200))),
                                          clock: clock) { ThreeRows(order: order.wrappedValue) }
        order.wrappedValue = ["c", "a", "b"]
        try await window.flush()
        XCTAssertEqual(try window.element("c").frame(), Rect(x: 0, y: 0, width: 200, height: 40))
        XCTAssertEqual(try window.element("a").frame().y, 0, "a moved child sets out from where it stood")
        try await clock.advance(by: .seconds(2))
        XCTAssertEqual(try window.element("a").frame().y, 40)
        try await window.close()
    }

    /// Steps of ten milliseconds and a last, shorter one: 25 milliseconds on, an eighth of the way.
    func testAnAdvanceEndsOnAShorterStep() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        try window.element("fade.go").send(.activate)
        try await clock.advance(by: .milliseconds(25), step: .milliseconds(10))

        XCTAssertEqual(clock.now, .milliseconds(25))
        XCTAssertEqual(
            try XCTUnwrap(window.element("fade.box").value(VisualElementContract.opacity)), 0.875, accuracy: 0.001)
        try await window.close()
    }

    /// Stopped half-way with no wall time: the handler hears `.stopped`, and the box stays there however far the
    /// clock goes on.
    func testAMovementStoppedHalfWayStaysThere() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }
        let box = try window.element("fade.box")

        try window.element("fade.go").send(.activate)
        try await clock.advance(by: .milliseconds(100))
        try window.element("fade.stop").send(.activate)
        try await window.flush()

        XCTAssertEqual(try window.element("fade.said").value(TextElementContract.text), "stopped")
        try await clock.advance(by: .milliseconds(300))
        XCTAssertEqual(try XCTUnwrap(box.value(VisualElementContract.opacity)), 0.5, accuracy: 0.001)
        try await window.close()
    }

    /// A clock is never wound back, and its step is longer than nothing.
    func testAClockIsNotWoundBackNorByNoStep() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        await XCTAssertThrowsFailure { try await clock.advance(by: .milliseconds(-1)) }
        await XCTAssertThrowsFailure { try await clock.advance(by: .milliseconds(10), step: .zero) }
        try await clock.advance(by: .zero)
        XCTAssertEqual(clock.now, .zero)
        try await window.close()
    }

    /// One clock winds one window: a second on it is refused while the first stands, and taken once it closed.
    func testAClockWindsOneWindowAtATime() async throws {
        let clock = TestClock()
        let first = try await TestWindow(clock: clock) { FadingPage() }

        await XCTAssertThrowsFailure { _ = try await TestWindow(clock: clock) { FadingPage() } }
        XCTAssertNoThrow(try first.element("fade.box"), "the refused window closed nothing")

        try await first.close()
        let second = try await TestWindow(clock: clock) { FadingPage() }
        XCTAssertNoThrow(try second.element("fade.box"))
        try await second.close()
    }

    /// A closed window is wound no more; flushing it and closing it again do nothing.
    func testAnAdvanceAfterTheWindowClosedFails() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }
        try await window.close()

        await XCTAssertThrowsFailure { try await clock.advance(by: .milliseconds(10)) }
        try await window.flush()
        try await window.close()

        await XCTAssertThrowsFailure { try await TestClock().advance(by: .milliseconds(10)) }
    }

    /// Closing a window with a movement under way waits for no animation: the clock stands where the test left it.
    func testClosingSpeedsNoTimeUp() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }

        try window.element("fade.go").send(.activate)
        try await clock.advance(by: .milliseconds(50))
        try await window.close()

        XCTAssertEqual(clock.now, .milliseconds(50))
    }

    /// `perform` waits by running frames: in a window wound by hand it refuses, and names `send`.
    func testPerformRefusesInAWindowWoundByHand() async throws {
        let clock = TestClock()
        let window = try await TestWindow(clock: clock) { FadingPage() }
        let go = try window.element("fade.go")

        do {
            try await go.perform(.activate)
            XCTFail("perform ran in a window wound by hand")
        } catch let failure as TestFailure {
            XCTAssertTrue(failure.description.contains("send(_:)"), failure.description)
        }
        XCTAssertEqual(try window.element("fade.said").value(TextElementContract.text), "still", "and did nothing")
        try await window.close()
    }

    /// An ordinary window sends too: the act lands at the next flush, with no second of frames run.
    func testAnOrdinaryWindowSendsAndFlushes() async throws {
        let window = try await TestWindow(motionLaw: .none) { FadingPage() }

        try window.element("fade.stop").send(.activate)
        try await window.flush()

        XCTAssertNoThrow(try window.element("fade.box"))
        try await window.close()
    }

    /// An ordinary window's `perform` runs the frames its act began: a width the act changed stands in the frame, under
    /// the window's motion law, once `perform` returns.
    func testAnOrdinaryWindowPerformsAWidthIntoTheFrame() async throws {
        let width = State(wrappedValue: 80.0)
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 200, height: 200)))) {
            VStack {
                Button("Narrow") { width.wrappedValue = 40 }.accessibilityIdentifier("narrow")
                Text("Narrowed").width(width.wrappedValue).height(40).accessibilityIdentifier("narrowed")
            }
        }
        XCTAssertEqual(try window.element("narrowed").frame().width, 80)
        try await window.element("narrow").perform(.activate)
        XCTAssertEqual(try window.element("narrowed").frame(), Rect(x: 80, y: 0, width: 40, height: 40))
        try await window.close()
    }

    /// An act performed waits for the window to settle: a child it moved stands at its new place.
    func testAnOrdinaryWindowPerformsAMoveToItsEnd() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            VStack {
                Button("Turn") { order.wrappedValue = ["c", "a", "b"] }.height(40).accessibilityIdentifier("turn")
                ThreeRows(order: order.wrappedValue)
            }
        }
        XCTAssertEqual(try window.element("c").frame().y, 120)
        try await window.element("turn").perform(.activate)
        XCTAssertEqual(try window.element("c").frame().y, 40)
        try await window.close()
    }

    /// A child moved in a sheet travels as one on the page does.
    func testAChildMovedInASheetTravelsAsTheClockAdvances() async throws {
        let order = State(wrappedValue: ["a", "b", "c"])
        let clock = TestClock()
        let layout = TestLayout(size: Size(width: 200, height: 200))
        let window = try await TestWindow(configuration: .init(layout: layout), clock: clock) {
            Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                VStack {
                    ForEach(order.wrappedValue, id: \.self) { name in
                        Text(name).width(200).height(40).accessibilityIdentifier(name)
                    }
                }
            }
        }
        let moved = try window.element("c")
        let stood = try moved.frame().y
        order.wrappedValue = ["c", "a", "b"]
        try await window.flush()
        XCTAssertEqual(try moved.frame().y, stood, "a flush moves no time")
        try await clock.advance(by: .milliseconds(50))
        let between = try moved.frame().y
        XCTAssertTrue(between < stood && between > stood - 80, "\(between)")
        try await window.close()
    }
}

/// Rows 200 points wide in `order`, each its name's words 40 points wide in its middle.
private struct ThreeRows: View {
    let order: [String]

    var body: some View {
        VStack {
            ForEach(order, id: \.self) { name in
                VStack {
                    Text(name).width(40).height(40).accessibilityIdentifier("\(name).words")
                }
                .width(200).height(40).accessibilityIdentifier(name)
            }
        }
    }
}

/// A box a button fades out over 200 milliseconds, linearly, another stops, and words saying how the fade ended.
private struct DelayedQuery: View {
    @State private var query = ""
    let lookup: @MainActor (String) -> Void

    var body: some View {
        TextField($query).accessibilityIdentifier("query")
            .onChanged(query, debounce: .milliseconds(300), policy: .cancelPrevious) { _, value in
                lookup(value)
            }
    }
}

private struct FadingPage: View {
    @State private var fade = 1.0
    @State private var said = "still"

    var body: some View {
        VStack {
            Rectangle()
                .opacity($fade)
                .accessibilityIdentifier("fade.box")
            Text(said)
                .accessibilityIdentifier("fade.said")
            Button("Go", policy: .ignoreWhileRunning) {
                said = "moving"
                guard let channel = $fade.motionChannel else { return }
                let result = try await channel.move(to: 0, .eased(.milliseconds(200), curve: .linear)).result()
                try Task.checkCancellation()
                said = result == .reached ? "reached" : "\(result)"
            }
            .accessibilityIdentifier("fade.go")
            Button("Stop") { try $fade.motionChannel?.stop() }
                .accessibilityIdentifier("fade.stop")
        }
    }
}

/// Fails unless `body` throws a `TestFailure`.
@MainActor
private func XCTAssertThrowsFailure(
    _ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line
) async {
    do {
        try await body()
        XCTFail("no failure was thrown", file: file, line: line)
    } catch is TestFailure {
    } catch {
        XCTFail("\(error) is no TestFailure", file: file, line: line)
    }
}
