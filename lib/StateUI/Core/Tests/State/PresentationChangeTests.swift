// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A change of the presentation in the core: the writes it runs, the record the next render carries, and the
/// host's two answers reaching whoever waits.
@MainActor
final class PresentationChangeTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        _ = Renderer.shared.takeChanges()
    }

    /// A change on the panel, and the record a render would carry for it.
    private func made(_ update: () -> Void = {}) throws -> (change: PresentationChange, record: HostPresentationChange) {
        let change = try pinned(VStack {}, at: .named("panel")).presentationChange(update)
        return (change, try XCTUnwrap(Renderer.shared.takeChanges().first))
    }

    /// A HANDLE ON NO VIEW THROWS BEFORE THE WRITES: they are not run, and no render carries a change.
    func testAHandleOnNoViewThrowsBeforeTheWrites() {
        var ran = false

        XCTAssertThrowsError(try Control<Stack>().presentationChange { ran = true })

        XCTAssertFalse(ran)
        XCTAssertTrue(Renderer.shared.takeChanges().isEmpty)
    }

    /// THE WRITES RUN AT ONCE AND THE NEXT RENDER CARRIES THE CHANGE, ONCE: where its view stands and two waiters
    /// of its own - and the change asks for that render, whatever its writes ask for.
    func testTheNextRenderCarriesTheChangeOnce() throws {
        var ran = false
        XCTAssertFalse(Renderer.shared.needsRender)

        _ = try pinned(VStack {}, at: .named("panel")).presentationChange { ran = true }

        XCTAssertTrue(ran, "before the call returns")
        XCTAssertTrue(Renderer.shared.needsRender, "a change with no write a view reads still asks for its render")
        let carried = Renderer.shared.takeChanges()
        XCTAssertEqual(carried.map(\.place), [[.named("panel")]])
        XCTAssertNotEqual(carried.first?.applied, carried.first?.settled)
        XCTAssertTrue(Renderer.shared.takeChanges().isEmpty, "a render later carries it no more")
    }

    /// THE CHANGE NAMES THE STATES A HOST CARRIES THAT ITS WRITES SENT SOMEWHERE - by the numbers the host knows
    /// them by, in ascending order - and none it did not write, nor one no host carries; a change made inside
    /// another's writes is the outer one's too.
    func testTheChangeNamesTheCarriedStatesItsWritesSent() throws {
        let fade = State(wrappedValue: 1.0)
        let shift = State(wrappedValue: 0.0)
        let untouched = State(wrappedValue: 0.0)
        let plain = State(wrappedValue: false)
        let renders = Renders()
        renders.render(Rectangle().opacity(fade.projectedValue).translationX(shift.projectedValue)
            .translationY(untouched.projectedValue).node)
        let numbers = [fade, shift, untouched].map(\.number)
        _ = Renderer.shared.takeChanges()

        let panel = pinned(VStack {}, at: .named("panel"))
        _ = try panel.presentationChange {
            shift.wrappedValue = 40
            fade.wrappedValue = 0
            plain.wrappedValue = true
        }
        XCTAssertEqual(Renderer.shared.takeChanges().first?.states.map(\.state), [numbers[0], numbers[1]].sorted())

        _ = try panel.presentationChange {
            fade.wrappedValue = 0.5
            _ = try? panel.presentationChange { shift.wrappedValue = 10 }
        }
        let nested = Renderer.shared.takeChanges()
        XCTAssertEqual(
            nested.map { $0.states.map(\.state) }, [[numbers[1]], [numbers[0], numbers[1]].sorted()], "the inner one first")
        XCTAssertNil(Renderer.shared.board.recording, "no change being made, nothing is noted")
        _ = renders
    }

    /// THE CHANGE NAMES THE LANES IT SENT, of a state of several numbers those it wrote alone; the states converted from what it
    /// wrote with them, and none converted from a write before it. A value the state has already sends nothing.
    func testTheChangeNamesTheLanesItsWritesSent() throws {
        let place = State(wrappedValue: Point(x: 0, y: 0))
        let part = State(wrappedValue: 0.0)
        let earlier = State(wrappedValue: 0.0)
        let shown = part.projectedValue.convert({ $0 * 100 }, back: { $0 / 100 })
        let before = earlier.projectedValue.convert({ $0 * 100 }, back: { $0 / 100 })
        let renders = Renders()
        renders.render(VStack {
            ScrollView { Text("words") }.scrollOffset(place.projectedValue)
            Rectangle().translationX(shown).translationY(before)
        }.node)
        _ = Renderer.shared.takeChanges()
        let panel = pinned(VStack {}, at: .named("panel"))
        func sent(_ update: () -> Void) throws -> [HostSentState] {
            _ = try panel.presentationChange(update)
            return try XCTUnwrap(Renderer.shared.takeChanges().first).states
        }

        XCTAssertEqual(try sent { place.wrappedValue.y = 40 }, [
            HostSentState(state: place.number, lanes: 0b10, crossings: [HostSentCrossing(number: 1, lanes: 0b10)]),
        ])
        XCTAssertEqual(try sent { place.wrappedValue = Point(x: 0, y: 40) }, [], "where it is going already")

        earlier.wrappedValue = 1
        let converted = try sent { part.wrappedValue = 1 }
        XCTAssertEqual(converted.map(\.lanes), [1], "the state shown, converted from the one written")
        _ = renders
    }

    /// THE HOST'S TWO ANSWERS REACH THEIR OWN WAITERS, each once: the application first, the end apart from it.
    func testTheHostsTwoAnswersReachTheirWaiters() async throws {
        let (change, record) = try made()
        var applied: Bool?
        var settled: PresentationResult?
        let first = Task { @MainActor in applied = try await change.applied() }
        let second = Task { @MainActor in settled = try await change.settled() }
        await settle()
        XCTAssertNil(applied, "nobody is answered before the host says")
        XCTAssertNil(settled)

        XCTAssertTrue(HostBoundary.answer(record.applied, applied: true))
        try await first.value
        XCTAssertEqual(applied, true)
        XCTAssertNil(settled, "the end is another answer")

        XCTAssertTrue(HostBoundary.answer(record.settled, settled: .interrupted))
        try await second.value
        XCTAssertEqual(settled, .interrupted)
        XCTAssertFalse(HostBoundary.answer(record.settled, settled: .settled), "answered once")
        let asked = try await change.settled()
        XCTAssertEqual(asked, .interrupted, "asked after the end, it answers at once")
    }

    /// EVERY RESULT CROSSES AS ITSELF.
    func testEveryResultCrossesAsItself() async throws {
        for result in [PresentationResult.settled, .notPresented, .interrupted] {
            let (change, record) = try made()
            HostBoundary.answer(record.applied, applied: false)
            HostBoundary.answer(record.settled, settled: result)

            let application = try await change.applied()
            let end = try await change.settled()
            XCTAssertFalse(application)
            XCTAssertEqual(end, result)
        }
    }

    /// A HOST THAT WENT SHOWS NOTHING: a waiter it failed, or one the application's end took, hears so.
    func testAHostThatWentShowsNothing() async throws {
        let (change, record) = try made()

        HostBoundary.fail(record.applied, reason: "the host is closing")
        change.land(settled: .cancelled)

        let application = try await change.applied()
        let end = try await change.settled()
        XCTAssertFalse(application)
        XCTAssertEqual(end, .notPresented)
    }

    /// A WAITER WHOSE TASK IS CANCELLED STOPS ALONE: the change ends all the same, for whoever else waits.
    func testACancelledWaiterStopsAloneAndTheChangeGoesOn() async throws {
        let (change, record) = try made()
        var cancelledEnded: Result<PresentationResult, any Error>?
        var otherEnded: PresentationResult?
        let cancelled = Task { @MainActor in
            do { cancelledEnded = .success(try await change.settled()) } catch { cancelledEnded = .failure(error) }
        }
        let other = Task { @MainActor in otherEnded = try await change.settled() }
        await settle()

        cancelled.cancel()
        await cancelled.value
        guard case .failure(let error) = cancelledEnded else { return XCTFail("the cancelled waiter heard an end") }
        XCTAssertTrue(error is CancellationError)
        XCTAssertNil(otherEnded, "the other waits on")

        HostBoundary.answer(record.settled, settled: .settled)
        try await other.value
        XCTAssertEqual(otherEnded, .settled)
    }

    /// A CONVERSION'S ARITHMETIC MAKES NO CHANGE, as it writes no state and sends no act: it would be worked out again for ever.
    func testAConversionCannotStartAPresentationChange() throws {
        let source = State(wrappedValue: 0.0)
        let panel = pinned(VStack {}, at: .named("panel"))
        var calls = 0
        var entered = false

        let shown = source.projectedValue.convert { value -> Double in
            if value == 1 {
                calls += 1
                if calls == 1 {
                    _ = try? panel.presentationChange { entered = true }
                }
            }
            return value * 100
        }

        let renders = Renders()
        renders.render(Rectangle().translationX(shown).node)
        _ = Renderer.shared.takeChanges()

        _ = try panel.presentationChange { source.wrappedValue = 1 }

        XCTAssertEqual(calls, 1, "the conversion re-entered itself")
        XCTAssertFalse(entered, "a conversion started a change")
        XCTAssertEqual(Renderer.shared.takeChanges().count, 1)
        _ = renders
    }

    /// A WRITE ITS CONVERSION REFUSES SENDS NOTHING: what was tried on the way back is taken off the change's record too.
    func testARefusedConversionWriteSendsNoState() throws {
        let steps = State(wrappedValue: 2.0)
        let shown = steps.projectedValue.convert(
            { $0 * 10 },
            back: { ($0 / 10).rounded() })
        let renders = Renders()
        renders.render(Rectangle().translationX(shown).node)
        let panel = pinned(VStack {}, at: .named("panel"))
        _ = Renderer.shared.takeChanges()

        _ = try panel.presentationChange { shown.wrappedValue = 47 }

        XCTAssertEqual(steps.wrappedValue, 2)
        XCTAssertEqual(shown.wrappedValue, 20)
        let record = try XCTUnwrap(Renderer.shared.takeChanges().first)
        XCTAssertTrue(record.states.isEmpty,
                      "the rejected proposal sent no destination")

        _ = try panel.presentationChange { steps.wrappedValue = 3 }
        let made = Renderer.shared.changes
        XCTAssertEqual(made.first?.states.count, 1, "the state shown, converted from the one written")
        shown.wrappedValue = 47
        XCTAssertEqual(Renderer.shared.changes, made, "nor takes anything from the change before it")
        _ = Renderer.shared.takeChanges()
        _ = renders
    }

    /// A NUMBER SENT ON BEFORE THE CHANGE'S RENDER IS THE CHANGE'S NO MORE, and the change says it was interrupted; sending on
    /// another number, or writing where the change sent it, takes nothing from it.
    func testANumberSentOnBeforeItsRenderIsTheChangesNoMore() throws {
        let place = State(wrappedValue: Point(x: 0, y: 0))
        let renders = Renders()
        renders.render(ScrollView { Text("words") }.scrollOffset(place.projectedValue).node)
        _ = Renderer.shared.takeChanges()
        let panel = pinned(VStack {}, at: .named("panel"))

        _ = try panel.presentationChange { place.wrappedValue = Point(x: 10, y: 40) }
        place.wrappedValue.y = 40
        XCTAssertEqual(Renderer.shared.changes.first?.states, [HostSentState(state: place.number, lanes: 0b11)])
        XCTAssertEqual(Renderer.shared.changes.first?.sentOn, [])

        place.wrappedValue.y = 80
        _ = try panel.presentationChange { place.wrappedValue.y = 90 }
        let carried = Renderer.shared.takeChanges()
        XCTAssertEqual(carried.map(\.states), [
            [HostSentState(state: place.number, lanes: 0b01, crossings: [HostSentCrossing(number: 1, lanes: 0b01)])],
            [HostSentState(state: place.number, lanes: 0b10, crossings: [HostSentCrossing(number: 1, lanes: 0b10)])],
        ])
        XCTAssertEqual(carried.map(\.sentOn), [[HostSentState(state: place.number, lanes: 0b10)], []])
        _ = renders
    }

    /// EACH NUMBER A CHANGE SENT SAYS BY WHICH CROSSING IT COMES - a command's own before it, and after it, are others' - and the
    /// host is told each crossing's number as it reads it.
    func testANumberSentSaysByWhichCrossingItComes() throws {
        let place = State(wrappedValue: Point(x: 0, y: 0))
        let renders = Renders()
        renders.render(ScrollView { Text("words") }.scrollOffset(place.projectedValue).node)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        let panel = pinned(VStack {}, at: .named("panel"))
        let channel = try XCTUnwrap(place.projectedValue.motionChannel)

        _ = try channel.move(to: Point(x: -10, y: -10), .none)
        _ = try panel.presentationChange {
            place.wrappedValue.y = 40
            _ = try? channel.move(to: Point(x: 5, y: 40))
        }
        let sent = try XCTUnwrap(Renderer.shared.takeChanges().first?.states.first).crossings
        let read = HostBoundary.cycle(now: 16, reducesMotion: false).changes.compactMap(\.crossing)
        XCTAssertEqual(read.count, 3)
        XCTAssertEqual(sent, [HostSentCrossing(number: read[1], lanes: 0b10), HostSentCrossing(number: read[2], lanes: 0b01)])

        place.wrappedValue.x = 7
        XCTAssertEqual(HostBoundary.cycle(now: 32, reducesMotion: false).changes.compactMap(\.crossing), [read[2] + 1])
        _ = renders
    }
}
