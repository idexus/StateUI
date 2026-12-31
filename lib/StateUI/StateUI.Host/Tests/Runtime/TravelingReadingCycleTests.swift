// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A view its layout's motion carries, read by key through the real display cycle, on a toolkit that lays nothing out as
/// a view's frame is set: what is read is where the frame just shown draws it.
/// Design: docs/design/host/runtime.md#two-rectangles
@MainActor
final class TravelingReadingCycleTests: XCTestCase {
    private final class Presenting: RuntimeToolkit {
        var laysOutAfterFrame = false
        /// How many times its windows were laid out.
        var laidOut = 0
        var onLayout: () -> Void = {}
        func layOutWindows() {
            laidOut += 1
            onLayout()
        }
        func presentRendered(touchedChrome: Bool) {}
        var onFrame: () -> Void = {}
        func presentFrame(movedChrome: Bool) { onFrame() }
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Presenting()

    /// A PLACE ON ITS WAY IS READ ON THE FRAME THAT DRAWS IT, each place once, and the last where it landed.
    func testAPlaceOnItsWayIsReadOnTheFrameThatDrawsIt() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let read = Read()
        reading = read
        Renderer.shared.setApplication(CarriedApplication())
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)

        func place(at y: Double) {
            runtime.travelingLayouts.place(
                view, mount: card.mount, at: Rect(x: 10, y: y, width: 100, height: 60), stated: [], words: .none,
                natural: { _ in Size(width: 100, height: 60) }, enter: nil,
                in: ArrangementMotion(law: .eased(.milliseconds(160), curve: .linear), lanes: .all, joins: true), room: nil)
        }
        func frame() {
            clock.time += 16
            runtime.pump.turn()
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
        place(at: 20)
        frame()
        XCTAssertEqual(read.drawn, [Rect(x: 10, y: 20, width: 100, height: 60)])

        place(at: 180)
        for _ in 0..<12 {
            frame()
            XCTAssertEqual(
                try XCTUnwrap(read.drawn.last).y, view.placedFrame.y, accuracy: 1e-9, "the view is drawn there on this frame")
        }
        XCTAssertEqual(view.placedFrame.y, 180)
        XCTAssertEqual(read.drawn.count, 11, "at rest, then the ten frames of the way: \(read.drawn.map(\.y))")
    }

    /// WHAT A SHEET SHOWS GOES NOWHERE AS THE VIEW IT IS SHOWN FROM TRAVELS: its layout's rectangle is its own window's.
    func testASheetStandsStillAsTheViewShowingItTravels() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Rectangle().sheet(isPresented: State(wrappedValue: true).projectedValue) { VStack { Text("Inside").id("inside") } }
            }
        })
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let inside = try XCTUnwrap(runtime.tree.root?.first(id: .named("inside")))
        for y in [20.0, 180] {
            runtime.travelingLayouts.place(
                try XCTUnwrap(card.native as? PlacedHalf), mount: card.mount, at: Rect(x: 10, y: y, width: 100, height: 60),
                stated: [], words: .none, natural: { _ in Size(width: 100, height: 60) }, enter: nil,
                in: ArrangementMotion(law: .eased(.milliseconds(160), curve: .linear), lanes: .all, joins: true), room: nil)
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
        }
        XCTAssertNotNil(card.travel, "the card arrived at once")
        let stands = [0.0, 0, 40, 20, 50, 60, 50, 60]
        XCTAssertEqual(inside.layoutFrame(from: stands).frame, stands, "what the card had left to go was added")
    }

    /// A PASS THAT SAYS NOTHING STARVES NO READING: on a toolkit that lays out after its frame, a place whose pass never
    /// came is read on the frame after, not first where its way ends.
    func testAPlaceWhosePassSaysNothingIsReadOnTheNextFrame() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let read = Read()
        reading = read
        Renderer.shared.setApplication(CarriedApplication())
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        toolkit.laysOutAfterFrame = true
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)
        for (y, frames) in [(20.0, 2), (180, 12)] {
            runtime.travelingLayouts.place(
                view, mount: card.mount, at: Rect(x: 10, y: y, width: 100, height: 60), stated: [], words: .none,
                natural: { _ in Size(width: 100, height: 60) }, enter: nil,
                in: ArrangementMotion(law: .eased(.milliseconds(160), curve: .linear), lanes: .all, joins: true), room: nil)
            for _ in 0..<frames {
                clock.time += 16
                runtime.pump.turn()
                runtime.displayCycle.frame(now: clock.time)
                runtime.pump.turn()
            }
        }
        let way = read.drawn.map(\.y).filter { $0 > 20 && $0 < 180 }
        XCTAssertGreaterThanOrEqual(way.count, 3, "read on its way: \(read.drawn.map(\.y))")
    }

    /// A READING THAT WRITES RUNS NO WAY OUT: a card's place read into a state something follows, the clock going on while
    /// the turn runs - each frame reads it once, and the turn after the frame ends where the frame left it.
    func testAReadingThatWritesLeavesTheWayToTheFrames() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let read = Read()
        reading = read
        Renderer.shared.setApplication(CarriedApplication())
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)
        for y in [20.0, 180] {
            runtime.travelingLayouts.place(
                view, mount: card.mount, at: Rect(x: 10, y: y, width: 100, height: 60), stated: [], words: .none,
                natural: { _ in Size(width: 100, height: 60) }, enter: nil,
                in: ArrangementMotion(law: .eased(.milliseconds(160), curve: .linear), lanes: .all, joins: true), room: nil)
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            runtime.pump.turn()
        }
        clock.creep = 1
        for step in 1...4 {
            let (before, began) = (read.drawn.count, clock.time)
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
            for _ in 0..<3 { runtime.pump.turnIfWanted() }
            XCTAssertLessThan(clock.time - began, 40, "frame \(step) ends where it stands: \(view.placedFrame.y)")
            XCTAssertLessThanOrEqual(read.drawn.count - before, 1, "read once: \(read.drawn.suffix(4).map(\.y))")
        }
        XCTAssertLessThan(view.placedFrame.y, 180, "on its way still")
    }

    /// A FRAME LAYS OUT FOR ITS READERS ALONE: before the cycle and after it while a view's frame is read, once more where
    /// what is read said something - and never on a toolkit whose own pass follows, or where nothing reads.
    func testAFrameLaysOutForItsReadersAlone() throws {
        for (reads, after) in [(true, false), (true, true), (false, false)] {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            reading = Read()
            Renderer.shared.setApplication(CarriedApplication())
            let home = Home()
            let runtime = HostRuntime(
                clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
            if reads { home.runtime = runtime }
            toolkit.laysOutAfterFrame = after
            runtime.toolkit = toolkit
            runtime.connectWindow()
            runtime.pump.turn()
            func frame() -> Int {
                toolkit.laidOut = 0
                clock.time += 16
                runtime.displayFrame(now: clock.time)
                return toolkit.laidOut
            }
            _ = frame()
            let lays = reads && !after
            XCTAssertEqual(runtime.frames.followsViews, reads)
            XCTAssertEqual(frame(), lays ? 2 : 0, "at rest, read \(reads), its own pass \(after)")
            runtime.frames.laidOut()
            toolkit.laidOut = 0
            runtime.displayCycle.frame(now: clock.time)
            runtime.frames.laidOut()
            XCTAssertEqual(frame(), lays ? 2 : 0, "said at the frame's start")
        }
    }

    /// A CHANGE IS ANSWERED ONCE ITS LAST PLACE IS READ: where the toolkit lays out after the frame, the last rectangle comes
    /// with its pass, and so does the answer.
    func testAChangeWaitsForThePassThatReadsItsLastPlace() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let read = Read()
        reading = read
        Renderer.shared.setApplication(CarriedApplication())
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false },
            makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        toolkit.laysOutAfterFrame = true
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()

        let root = try XCTUnwrap(runtime.tree.root)
        let card = try XCTUnwrap(root.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)
        func place(_ y: Double) {
            runtime.travelingLayouts.place(
                view, mount: card.mount,
                at: Rect(x: 10, y: y, width: 100, height: 60),
                stated: [], words: .none, natural: { _ in .zero }, enter: nil,
                in: ArrangementMotion(
                    law: .eased(.milliseconds(160), curve: .linear),
                    lanes: .all, joins: true), room: nil)
        }

        place(20)
        runtime.frames.laidOut()
        runtime.frames.reportLaidOut()
        let change = Renderer.shared.change(at: [root.id])
        let changes = runtime.tree.changes
        changes.begin(Renderer.shared.takeChanges(), in: runtime.tree)
        changes.reached(card, describesLayout: false)
        changes.close()
        place(180)

        for t in stride(from: 16.0, through: 144, by: 16) {
            clock.time = t
            runtime.displayFrame(now: t)
            runtime.frames.reportLaidOut()
        }
        clock.time = 176
        runtime.displayFrame(now: clock.time)
        XCTAssertTrue(runtime.frames.placesOwed)
        XCTAssertNotEqual(read.drawn.last?.y, 180)
        XCTAssertNil(change.answered.settled, "the last place is still owed")

        runtime.frames.reportLaidOut()
        XCTAssertEqual(read.drawn.last?.y, 180)
        clock.time = 192
        runtime.displayFrame(now: clock.time)
        XCTAssertEqual(change.answered.settled, .settled, "with the frame after")
    }

    /// THE LAYOUTS OF ONE DISPLAY FRAME SHARE ITS INSTANT, however long each takes: two animations setting out in them set
    /// out together.
    func testTheLayoutsOfADisplayFrameShareItsInstant() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        reading = Read()
        Renderer.shared.setApplication(CarriedApplication())
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false },
            makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        runtime.displayFrame(now: 16)

        var times: [Double] = []
        toolkit.onLayout = {
            times.append(runtime.displayCycle.presentationTime())
            times.append(runtime.displayCycle.presentationTime())
        }
        defer { toolkit.onLayout = {} }
        clock.time = 100
        clock.creep = 3
        runtime.displayFrame(now: 100)

        XCTAssertGreaterThanOrEqual(times.count, 4)
        XCTAssertEqual(Set(times), [100.0], "one instant for the frame's layouts")
    }

    /// A TURN BETWEEN TWO FRAMES ANSWERS NO CHANGE: it may come before the toolkit's pass, the last size not read yet.
    func testATurnBeforeTheToolkitsPassAnswersNoChange() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let (width, other) = (State(wrappedValue: 100.0), State(wrappedValue: 0))
        let panel = Control<Stack>()
        let read = Read()
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Rectangle()
                    .width(width.projectedValue)
                    .samples(\.presentationFrame) { read.drawn.append($0) }
                Text("\(other.wrappedValue)")
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(160), curve: .linear), for: width.projectedValue)
        })
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        toolkit.laysOutAfterFrame = true
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)
        func pass() throws {
            let width = try XCTUnwrap(card.number(VisualElementContract.width.token))
            view.placedFrame = Rect(x: 0, y: 0, width: width, height: 40)
            runtime.frames.laidOut()
            runtime.frames.reportLaidOut()
        }

        try pass()
        let change = try panel.presentationChange { width.wrappedValue = 200 }
        runtime.pump.turn()
        for t in [16.0, 80, 144] {
            clock.time = t
            runtime.displayFrame(now: t)
            try pass()
        }
        clock.time = 176
        runtime.displayFrame(now: clock.time)
        XCTAssertNil(change.answered.settled)

        other.wrappedValue += 1
        runtime.pump.turn()
        XCTAssertNotEqual(read.drawn.last?.width, 200)
        XCTAssertNil(change.answered.settled, "a turn came before the pass that reads the last width")

        try pass()
        XCTAssertEqual(read.drawn.last?.width, 200)
        clock.time = 192
        runtime.displayFrame(now: clock.time)
        XCTAssertEqual(change.answered.settled, .settled, "with the frame after")
    }

    /// A LAYOUT PASS THAT MOVED NOTHING ASKS FOR NO OTHER: a width on its way stands in the frame's pass, though what reads
    /// it there writes a state and takes a turn - else a toolkit laying out as long as it is told to never comes to an end.
    func testAPassBesideAWidthOnItsWayEnds() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let (width, heard) = (State(wrappedValue: 100.0), State(wrappedValue: 0))
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Rectangle()
                    .width(width.projectedValue)
                    .samples(\.presentationFrame) { _ in heard.wrappedValue += 1 }
                Text("\(heard.wrappedValue)")
            }
            .motionLaw(.eased(.milliseconds(160), curve: .linear), for: width.projectedValue)
        })
        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false }, makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        toolkit.laysOutAfterFrame = true
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)

        /// The toolkit lays out, and again for as long as it is told that something was laid out to say.
        func passes() throws -> Int {
            for pass in 1...10 {
                let width = try XCTUnwrap(card.number(VisualElementContract.width.token))
                if view.placedFrame.width != width {
                    view.placedFrame = Rect(x: 0, y: 0, width: width, height: 40)
                    runtime.frames.laidOut()
                }
                guard runtime.frames.reportLaidOut() else { return pass }
            }
            return .max
        }

        _ = try passes()
        width.wrappedValue = 200
        runtime.pump.turn()
        for t in [16.0, 80, 144, 176] {
            clock.time = t
            runtime.displayFrame(now: t)
            let said = heard.wrappedValue
            XCTAssertLessThanOrEqual(try passes(), 2, "one that says the width, one that says nothing, at \(t)")
            XCTAssertGreaterThan(heard.wrappedValue, said, "read in the frame's pass, at \(t)")
        }
        XCTAssertEqual(view.placedFrame.width, 200)
    }

    /// A CHANGE IS ANSWERED ONCE THE LAST SIZE IT MOVED IS READ: a width lands on the frame and is laid out by the toolkit's
    /// pass after it.
    func testAChangeWaitsForThePassThatReadsItsLastWidth() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let width = State(wrappedValue: 100.0)
        let panel = Control<Stack>()
        let read = Read()

        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Rectangle()
                    .width(width.projectedValue)
                    .samples(\.presentationFrame) { read.drawn.append($0) }
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(160), curve: .linear),
                       for: width.projectedValue)
        })

        let home = Home()
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false },
            makeNative: { PlacedHalf($0, in: home) }, log: { _ in })
        home.runtime = runtime
        toolkit.laysOutAfterFrame = true
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()

        let card = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let view = try XCTUnwrap(card.native as? PlacedHalf)

        func pass() throws {
            let w = try XCTUnwrap(card.number(VisualElementContract.width.token))
            view.placedFrame = Rect(x: 0, y: 0, width: w, height: 40)
            runtime.frames.laidOut()
            runtime.frames.reportLaidOut()
        }

        try pass()
        let change = try panel.presentationChange { width.wrappedValue = 200 }
        runtime.pump.turn()

        for t in [16.0, 80, 144] {
            clock.time = t
            runtime.displayFrame(now: t)
            try pass()
        }

        clock.time = 176
        runtime.displayFrame(now: clock.time)
        XCTAssertEqual(card.number(VisualElementContract.width.token), 200)
        XCTAssertNotEqual(read.drawn.last?.width, 200)
        XCTAssertNil(change.answered.settled,
                     "the final width has not been laid out")

        // The toolkit tells of a pass before it laid this view out.
        runtime.frames.laidOut()
        runtime.frames.reportLaidOut()
        XCTAssertNotEqual(read.drawn.last?.width, 200)
        XCTAssertNil(change.answered.settled, "a pass that reads the width before answers nothing")

        try pass()
        XCTAssertEqual(read.drawn.last?.width, 200)
        XCTAssertNil(change.answered.settled, "the frame that answers has yet to come")
        XCTAssertTrue(clock.held, "and is held for")
        clock.time = 192
        runtime.displayFrame(now: clock.time)
        XCTAssertEqual(change.answered.settled, .settled, "with the frame after")
        XCTAssertFalse(runtime.tree.changes.wantsFrames, "no frame is asked for once it is answered")
    }

    /// AN ACT THAT WAITED FOR THE NEXT FRAME OF A PRESENTATION THAT ENDS IS PERFORMED on what still stands, so whoever awaits it
    /// hears of it.
    func testAnActWaitingForAFrameIsPerformedAsThePresentationEnds() throws {
        let shift = State(wrappedValue: 0.0)
        Renderer.shared.setApplication(OneWindowApplication { Text("words").translationX(shift.projectedValue) })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        _ = try XCTUnwrap(shift.projectedValue.motionChannel).move(to: 100, .eased(.seconds(1), curve: .linear))
        runtime.pump.turn()

        // Sent as a frame is being shown, as by the handler of a movement that frame ends.
        var performed = 0
        toolkit.onFrame = { runtime.displayCycle.whenPresented { performed += 1 } }
        clock.time = 16
        runtime.displayCycle.frame(now: 16)
        toolkit.onFrame = {}
        XCTAssertEqual(performed, 0, "it waits for the frame after")

        runtime.endPresentation()
        XCTAssertEqual(performed, 1)
    }

    /// A MOVEMENT AN AUTHOR'S ANIMATOR FINISHED AS A FRAME WAS BEING SHOWN IS ANSWERED as its presentation ends: the core let go
    /// of it, and no frame comes to answer it.
    func testAMovementFinishedForTheNextFrameIsAnsweredAsThePresentationEnds() throws {
        let (shift, beside) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        Renderer.shared.setApplication(OneWindowApplication {
            Text("words").translationX(shift.projectedValue).translationY(beside.projectedValue)
                .engine(animating: shift.projectedValue) { _, motion in
                    motion.finish()
                    return .wait
                }
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        _ = try XCTUnwrap(beside.projectedValue.motionChannel).move(to: 100, .eased(.seconds(1), curve: .linear))
        runtime.pump.turn()

        var movement: MotionRun?
        toolkit.onFrame = {
            movement = try? shift.projectedValue.motionChannel?.move(to: 100)
            runtime.displayCycle.drain(now: 16)
        }
        clock.time = 16
        runtime.displayCycle.frame(now: 16)
        toolkit.onFrame = {}
        let sent = try XCTUnwrap(movement)
        XCTAssertNil(sent.resultSoFar, "it waits for the frame after")

        runtime.endPresentation()
        XCTAssertEqual(sent.resultSoFar, .reached)
    }

    /// AN ACT LEFT WITH NOBODY TO PERFORM IT IS ANSWERED: the toolkit let go of before the presentation ended.
    func testAnActLeftForAClosingHostGetsAnAnswer() throws {
        let shift = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        Renderer.shared.setApplication(OneWindowApplication {
            VStack { Text("Panel").translationX(shift.projectedValue) }
                .control(panel)
        })
        let runtime = HostRuntime(
            clock: clock, reducesMotion: { false },
            makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()

        try XCTUnwrap(shift.projectedValue.motionChannel)
            .move(to: 100, .eased(.seconds(1), curve: .linear))
        runtime.pump.turn()

        var answered = false
        let id = Renderer.shared.book { _ in answered = true }
        defer { _ = runtime.core.cancel(id) }
        let call = HostActCall(
            act: .presentationSample,
            arguments: [try panel.address.target],
            completion: id)

        toolkit.onFrame = {
            runtime.displayCycle.whenPresented { runtime.perform(call) }
        }
        clock.time = 16
        runtime.displayCycle.frame(now: 16)
        toolkit.onFrame = {}
        XCTAssertFalse(answered)

        runtime.toolkit = nil
        runtime.endPresentation()
        XCTAssertTrue(answered,
                      "the retired host discarded an awaited act")
    }

    /// WHAT CROSSED WHILE A CONTROL'S LOOK COVERED ITS PROPERTY IS KEPT, and is the change's still as the property shows it: a button
    /// let out of its disabled look a frame after a handler sent its scale goes on to where the state was sent.
    func testANumberSentUnderACoveredPropertyIsShownAsTheLookLeaves() throws {
        let (locked, stage, scale) = (State(wrappedValue: true), State(wrappedValue: 0), State(wrappedValue: 1.0))
        let panel = Control<Stack>()
        var made: PresentationChange?
        Renderer.shared.setApplication(OneWindowApplication {
            VStack {
                Button("Go").scale(scale.projectedValue)
                    .isEnabled(!locked.wrappedValue)
                    .controlState(.disabled) { $0.scale(0.5) }
            }
            .control(panel)
            .onChanged(stage.wrappedValue) { made = try panel.presentationChange { scale.wrappedValue = 3 } }
            .motionLaw(.eased(.milliseconds(640), curve: .linear), for: scale.projectedValue)
        })
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        func frames(_ count: Int) {
            for _ in 0..<count {
                runtime.pump.turn()
                clock.time += 16
                runtime.displayCycle.frame(now: clock.time)
            }
        }
        frames(2)
        stage.wrappedValue = 1
        frames(1)
        locked.wrappedValue = false
        frames(6)
        let change = try XCTUnwrap(made)
        XCTAssertEqual(scale.wrappedValue, 3)
        XCTAssertEqual(runtime.stateChannels.isActive, true)
        XCTAssertNil(change.answered.settled, "the button is on its way to where the change sent it")

        frames(60)
        XCTAssertEqual(change.answered.settled, .settled)
    }
}

/// The runtime the native halves follow through.
@MainActor
private final class Home {
    weak var runtime: HostRuntime?
}

/// A native half that stands where the host layer places it, and says so when asked.
@MainActor
private final class PlacedHalf: NativeElement, PlacedView, ViewFrameReporter {
    weak var element: MountedElement?
    let home: Home
    var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0)
    let presentsView = true

    init(_ element: MountedElement, in home: Home) {
        self.element = element
        self.home = home
    }

    func measured(width: Double?, height: Double?) -> HostChildSize { HostChildSize(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { viewFrameReadersChanged() }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func deactivate() {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}

    func frameNumbers() -> [Double]? {
        MountedElement.frameNumbers(
            place: placedFrame, corner: Point(x: placedFrame.x, y: placedFrame.y), content: Point(x: 0, y: 0))
    }

    func viewFrameReadersChanged() {
        guard let element, let runtime = home.runtime else { return }
        runtime.frames.follow(self, of: element, reads: element.readsOwnFrame)
    }

    func reportFrame() {
        guard let element, let runtime = home.runtime, let numbers = frameNumbers() else { return }
        element.reportFrame(numbers, in: runtime)
    }
}

/// What was read of the card.
@MainActor
private final class Read {
    var drawn: [Rect] = []
    /// The same into a state, which words follow.
    let state = State(wrappedValue: 0.0)
}

@MainActor private var reading = Read()

private struct CarriedApplication: Application {
    var body: some Scene { WindowGroup { CarriedPage() } }
}

private struct CarriedPage: View {
    var body: some View {
        let read = reading

        VStack {
            Rectangle().samples(\.presentationFrame) {
                read.drawn.append($0)
                read.state.wrappedValue = $0.y
            }
            Text(read.state.projectedValue.convert { "at \($0)" })
        }
    }
}
