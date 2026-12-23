// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A view's frame read by key, `.samples(\.layoutFrame…)` and `.samples(\.presentationFrame…)`, through the real
/// display cycle and a native half that follows its view as a host's does: the view is followed as the reading
/// begins, and what it stands at is delivered once the frame showing it is shown, or its layout pass is done.
@MainActor
final class FrameReadingCycleTests: XCTestCase {
    private final class Presenting: RuntimeToolkit {
        func presentRendered(touchedChrome: Bool) {}
        func presentFrame(movedChrome: Bool) {}
        func perform(_ call: HostActCall) {}
        func open(link address: String) {}
        func turn(_ toggle: MountedElement) {}
        func focus(_ element: MountedElement) {}
    }

    private let clock = WoundClock()
    private let toolkit = Presenting()
    private let room = Room()
    private let standing = Rect(x: 10, y: 20, width: 100, height: 60)

    /// The page mounted by a turn alone: its rectangle read, and nothing said of where it stands yet.
    private func mounted() throws -> (runtime: HostRuntime, model: Model, view: MountedElement) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
        held = model
        Renderer.shared.setApplication(FramedApplication())
        let room = room
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { element in
            StandingView(element, in: room)
        }, log: { _ in })
        room.runtime = runtime
        runtime.toolkit = toolkit
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, model, try XCTUnwrap(runtime.tree.root?.first(id: .named("measured"))))
    }

    private func frame(_ runtime: HostRuntime, _ milliseconds: Double = 16) {
        clock.time += milliseconds
        runtime.pump.turn()
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// The toolkit laid the rectangle out anew, and a frame of the display says so.
    private func stands(_ runtime: HostRuntime, at numbers: [Double], _ milliseconds: Double = 16) {
        room.numbers = numbers
        runtime.frames.laidOut()
        frame(runtime, milliseconds)
    }

    /// A VIEW IS FOLLOWED AS ITS FRAME COMES TO BE READ, AND THE FIRST READING COMES AT REST: the render that
    /// mounts it asks for one frame, and that frame hands every reading where the view stands.
    func testAFrameIsReadAsItsViewFirstStands() throws {
        let (runtime, model, view) = try mounted()
        XCTAssertTrue(view.readsOwnFrame, "a frame read by key is a frame the tree reads")
        XCTAssertTrue(clock.held, "the frame that says where the view stands is asked for")
        XCTAssertEqual(model.room, .zero, "its host has not said where it stands yet")

        frame(runtime)
        XCTAssertEqual(model.room, standing)
        XCTAssertEqual(model.sides, [100])
        XCTAssertEqual(model.drawn, [standing])
        XCTAssertEqual(model.paced, [100], "the first of a paced reading comes at once")
        XCTAssertEqual(view.shownValue(.layoutFrame).flatMap(FrameReport.init(memberValue:))?.frame, standing)
        XCTAssertFalse(clock.held, "nothing moves")
    }

    /// A FRAME IS READ AS THE TOOLKIT'S LAYOUT PASS ENDS, WITH NO FRAME OF THE DISPLAY: what the pass laid out is
    /// what is drawn.
    func testAFrameIsReadInTheLayoutPassWithNoFrameOfTheDisplay() throws {
        let (runtime, model, _) = try mounted()

        XCTAssertTrue(runtime.frames.reportLaidOut())
        XCTAssertEqual(model.room, standing)
        XCTAssertEqual(model.sides, [100])
    }

    /// A VIEW RESIZED WITH NOTHING ELSE MOVING IS READ: by the layout pass that resized it, and by a frame of
    /// the display where no pass says so.
    func testAResizeWithNothingElseMovingIsRead() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)

        room.numbers = [10, 20, 140, 60, 10, 20, 10, 20]
        runtime.frames.laidOut()
        XCTAssertTrue(clock.held, "a frame is asked for")
        XCTAssertTrue(runtime.frames.reportLaidOut())
        XCTAssertEqual(model.room.width, 140)
        XCTAssertEqual(model.sides, [100, 140])

        stands(runtime, at: [10, 20, 180, 60, 10, 20, 10, 20])
        XCTAssertEqual(model.room.width, 180)
        XCTAssertEqual(model.sides, [100, 140, 180])
        XCTAssertFalse(clock.held)
    }

    /// A PART OF A FRAME IS DELIVERED ONLY AS THAT PART CHANGES: the view moved aside keeps its width, so the
    /// reading of its width hears nothing - and a paced one books no wake.
    func testAPartIsDeliveredOnlyAsItChanges() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)

        stands(runtime, at: [30, 20, 100, 60, 30, 20, 30, 20])
        XCTAssertEqual(model.room.x, 30, "the whole frame is read")
        XCTAssertEqual(model.sides, [100], "its width stands")
        XCTAssertEqual(model.paced, [100])
        XCTAssertNil(runtime.displayCycle.wake.time, "a part that stands waits for nothing")
        XCTAssertFalse(clock.held)
    }

    /// ANOTHER PART READ IN THE SAME PLACE IS ANOTHER OBSERVATION: it is handed what the view shows at rest,
    /// with no frame.
    func testAnotherPartInTheSamePlaceIsAnotherObservation() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)
        XCTAssertEqual(model.sides, [100])

        model.tall = true
        runtime.pump.turn()
        XCTAssertEqual(model.sides, [100, 60], "the height, which the view already shows")
        XCTAssertFalse(clock.held, "nothing moves")
    }

    /// THE LAST VALUE INSIDE A WINDOW ARRIVES AS THE WINDOW ENDS, BY ONE WAKE: no frame runs meanwhile, and
    /// none after.
    func testTheLastValueInsideAWindowArrivesAtItsEndByOneWake() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)
        XCTAssertEqual(model.paced, [100])

        stands(runtime, at: [10, 20, 140, 60, 10, 20, 10, 20])
        XCTAssertEqual(model.paced, [100], "inside the window")
        XCTAssertFalse(clock.held, "no frame runs while the reading waits")
        let wake = try XCTUnwrap(runtime.displayCycle.wake.time, "no wake was armed for the window's end")

        clock.time = wake
        runtime.displayCycle.wake.fire()
        XCTAssertTrue(clock.held, "the deadline asks for a frame")
        frame(runtime, 0)
        XCTAssertEqual(model.paced, [100, 140], "the last value arrives, once")
        XCTAssertFalse(clock.held)
        XCTAssertNil(runtime.displayCycle.wake.time)
    }

    /// A LAST VALUE READ IN A LAYOUT PASS WAITS FOR ITS WINDOW TOO: the frame the pass asked for arms the one wake,
    /// and the value arrives with it.
    func testALastValueReadInALayoutPassIsWokenAtItsWindowsEnd() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)

        clock.time += 16
        room.numbers = [10, 20, 140, 60, 10, 20, 10, 20]
        runtime.frames.laidOut()
        XCTAssertTrue(runtime.frames.reportLaidOut())
        XCTAssertEqual(model.room.width, 140, "a reading with no pace is handed it in the pass")
        XCTAssertEqual(model.paced, [100], "inside the window")

        frame(runtime, 0)
        XCTAssertFalse(clock.held, "no frame runs while the reading waits")
        let wake = try XCTUnwrap(runtime.displayCycle.wake.time, "no wake was armed for the window's end")
        clock.time = wake
        runtime.displayCycle.wake.fire()
        frame(runtime, 0)
        XCTAssertEqual(model.paced, [100, 140])
        XCTAssertNil(runtime.displayCycle.wake.time)
    }

    /// A READING THAT ENDS WHILE IT WAITS TAKES ITS WAKE WITH IT: what waited for its window is delivered to
    /// nobody, and nothing is left to ask for a frame.
    func testAWaitingReadingThatEndsLeavesNoWake() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)
        stands(runtime, at: [10, 20, 140, 60, 10, 20, 10, 20])
        XCTAssertEqual(model.paced, [100], "inside the window")
        let wake = try XCTUnwrap(runtime.displayCycle.wake.time, "no wake was armed for the window's end")

        model.reads = false
        runtime.pump.turn()
        clock.time = wake
        if runtime.displayCycle.wake.time != nil { runtime.displayCycle.wake.fire() }
        frame(runtime, 0)

        XCTAssertEqual(model.paced, [100], "what waited as its reading ended is delivered to nobody")
        XCTAssertNil(runtime.displayCycle.wake.time, "no wake stands for a reading that ended")
        XCTAssertFalse(clock.held)
    }

    /// A TRANSFORM PRESENTED IS READ ON THE FRAME THAT SHOWS IT: the rectangle around what is drawn follows the
    /// scale the frame just presented, and ends twice as wide.
    func testAPresentedTransformIsReadOnTheFrameThatShowsIt() throws {
        let (runtime, model, view) = try mounted()
        frame(runtime)

        model.scale = 2
        for _ in 0..<14 {
            frame(runtime)
            let shown = try XCTUnwrap(view.shownValue(.scale).flatMap(Double.init(memberValue:)))
            XCTAssertEqual(try XCTUnwrap(model.drawn.last).width, 100 * shown, accuracy: 0.001, "scale \(shown)")
        }
        XCTAssertEqual(model.drawn.last?.width, 200)
        XCTAssertGreaterThan(model.drawn.count, 5, "the frames on the way: \(model.drawn.map(\.width))")
        XCTAssertEqual(model.room, standing, "where its layout puts it is no other")
    }

    /// A VIEW READ BY KEY THAT IS MADE ANEW IS STILL READ: no patch carries a reading, so the element that takes
    /// the place is followed in its turn and handed where it stands.
    func testAViewMadeAnewIsStillRead() throws {
        let (runtime, model, _) = try mounted()
        frame(runtime)
        let before = try XCTUnwrap(runtime.tree.root?.first(id: .named("words")))
        XCTAssertEqual(model.words, [100])
        let followed = runtime.frames.entries

        model.selectable = true
        runtime.pump.turn()
        let after = try XCTUnwrap(runtime.tree.root?.first(id: .named("words")))
        XCTAssertFalse(after === before, "the element was made anew")
        XCTAssertTrue(after.readsOwnFrame, "the one that took its place is read")
        XCTAssertEqual(runtime.frames.entries, followed, "and followed, the one that left let go")

        stands(runtime, at: [10, 20, 140, 60, 10, 20, 10, 20])
        XCTAssertEqual(model.words, [100, 140])
    }

    /// A VIEW THAT LEAVES WHILE READ AND HEARD IS FOLLOWED NO MORE: its reading ends with it, and nothing asks its
    /// host to follow a view that is the application's no more - though something keeps the element a while,
    /// as a view kept while it leaves is.
    func testAViewThatLeavesWhileReadAndHeardIsFollowedNoMore() throws {
        let (runtime, model, kept) = try mounted()
        model.heard = true
        frame(runtime)
        let followed = runtime.frames.entries

        model.gone = true
        runtime.pump.turn()
        XCTAssertNil(runtime.tree.root?.first(id: .named("measured")))
        XCTAssertNotEqual(kept.lifecycle, .active)
        XCTAssertEqual(runtime.frames.entries, followed - 1, "the view that left is followed no more")
    }

    /// A READING THAT ENDS LETS THE VIEW GO, AND ONE THAT BEGINS AGAIN IS HANDED NOTHING STALE: where the view
    /// stood while nobody read it is not what it stands at.
    func testAReadingBegunAgainIsHandedWhereTheViewStandsNow() throws {
        let (runtime, model, view) = try mounted()
        frame(runtime)
        let followed = runtime.frames.entries

        model.reads = false
        runtime.pump.turn()
        XCTAssertFalse(view.readsOwnFrame)
        XCTAssertEqual(runtime.frames.entries, followed - 1, "the view is followed no more")

        room.numbers = [10, 20, 220, 60, 10, 20, 10, 20]
        model.reads = true
        runtime.pump.turn()
        XCTAssertEqual(model.sides, [100], "nothing is read before its host says where it stands")
        frame(runtime)
        XCTAssertEqual(model.sides, [100, 220])
        XCTAssertEqual(model.room.width, 220)
    }

    /// A PRESENTATION THAT ENDED ASKS FOR NO FRAME, a reading it waited to take later neither.
    func testEndingThePresentationCancelsItsReadingDeadline() throws {
        let (runtime, _, _) = try mounted()
        frame(runtime)
        stands(runtime, at: [10, 20, 140, 60, 10, 20, 10, 20])

        let deadline = try XCTUnwrap(runtime.displayCycle.wake.time)
        XCTAssertFalse(clock.held)

        runtime.endPresentation()
        XCTAssertNil(runtime.displayCycle.wake.time,
                     "the retired presentation kept its deadline")

        clock.time = deadline
        runtime.displayCycle.wake.fire()
        XCTAssertFalse(clock.held,
                       "the deadline restarted the retired clock")
    }
}

/// Where the rectangle stands, as a toolkit would say it, and the runtime its native half follows through.
@MainActor
private final class Room {
    var numbers: [Double] = [10, 20, 100, 60, 10, 20, 10, 20]
    weak var runtime: HostRuntime?
}

/// A native half that follows its view while the tree reads where it stands, as every host's does.
@MainActor
private final class StandingView: NativeElement, ViewFrameReporter {
    weak var element: MountedElement?
    let room: Room
    let presentsView = true

    init(_ element: MountedElement, in room: Room) {
        self.element = element
        self.room = room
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
    func frameNumbers() -> [Double]? { room.numbers }

    func viewFrameReadersChanged() {
        guard let element, let runtime = room.runtime else { return }
        runtime.frames.follow(self, of: element, reads: element.readsOwnFrame)
    }

    func reportFrame() {
        guard let element, let runtime = room.runtime else { return }
        element.reportFrame(room.numbers, in: runtime)
    }
}

/// What the page reads of its rectangle, and what was read.
@MainActor
private final class Model {
    @State var room = Rect.zero
    @State var reads = true
    @State var tall = false
    @State var scale = 1.0
    @State var selectable = false
    @State var heard = false
    @State var gone = false
    var sides: [Double] = []
    var words: [Double] = []
    var paced: [Double] = []
    var drawn: [Rect] = []
}

@MainActor private var held = Model()

private struct FramedApplication: Application {
    var body: some Scene { WindowGroup { FramedPage() } }
}

private struct FramedPage: View {
    var body: some View {
        let model = held
        var view = Rectangle()
            .width(100)
            .height(60)
            .scale(model.scale)
            .motionLaw(.eased(.milliseconds(160), curve: .linear), .transform)
        if model.reads {
            view = view
                .samples(\.layoutFrame, into: model.$room)
                .samples(model.tall ? \.layoutFrame.height : \.layoutFrame.width) { model.sides.append($0) }
                .samples(\.presentationFrame.width, .every(.milliseconds(100))) { model.paced.append($0) }
                .samples(\.presentationFrame) { model.drawn.append($0) }
        }
        if model.heard { view = view.samples(\.layoutFrame) { _ in } }
        return VStack {
            if !model.gone { view.id("measured") }
            // A text is made anew as it turns selectable.
            Text("words")
                .isSelectable(model.selectable)
                .samples(\.layoutFrame.width) { model.words.append($0) }
                .id("words")
        }
    }
}
