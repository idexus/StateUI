// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A reading of what a view shows of one property, `.samples(key…)`, through the real display cycle: the value the
/// view shows - a state's on its way, a described change's as it travels, what the native control holds -
/// delivered once its frame is shown.
@MainActor
final class ShownReadingCycleTests: XCTestCase {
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
    private let hand = Hand()

    private func mounted(reach: Double? = nil, frames: Bool = true) -> (runtime: HostRuntime, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model()
        held = model
        Renderer.shared.setApplication(ReadApplication())
        let hand = hand
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { element in
            ReachingView(element, reach: reach, hand: hand)
        }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        // With no frame asked for, a turn alone runs: the render that mounts the page.
        if frames { frame(runtime) } else { runtime.pump.turn() }
        return (runtime, model)
    }

    private func frame(_ runtime: HostRuntime, _ milliseconds: Double = 16) {
        clock.time += milliseconds
        runtime.pump.turn()
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// A READING BEGINS WITH WHAT ITS VIEW SHOWS AT REST, and a state's movement is read frame by frame: the
    /// thumb's value on its way, the last where it came to rest - while the state itself said the destination
    /// from the first.
    func testAStatesMovementIsReadAsItsViewShowsIt() throws {
        let (runtime, model) = mounted()
        XCTAssertEqual(model.read, [0.2], "the first reading: the thumb at rest")

        model.level = 1
        for _ in 0..<16 { frame(runtime) }

        XCTAssertEqual(model.read.last, 1)
        XCTAssertGreaterThan(model.read.count, 5, "the frames on the way: \(model.read)")
        XCTAssertEqual(model.read, model.read.sorted(), "in the order shown")
        XCTAssertTrue(model.read.dropFirst().dropLast().allSatisfy { $0 > 0.2 && $0 < 1 })
    }

    /// A READING IS TOLD AS A RENDER IS APPLIED, WITH NO FRAME OF THE DISPLAY: a view that mounts at rest hands
    /// its reading what it shows, and a description that changes at rest is read - nothing moves, so no frame
    /// would come to say it.
    func testAReadingIsToldAsARenderIsAppliedWithNoFrame() throws {
        let (runtime, model) = mounted(frames: false)
        XCTAssertEqual(model.read, [0.2], "the thumb at rest, told by the render that mounted it")
        XCTAssertEqual(model.width, 120)
        XCTAssertFalse(clock.held, "nothing moves")

        model.wide = true
        runtime.pump.turn()
        XCTAssertEqual(model.width, 160, "the width the description now says, read with no frame")
    }

    /// A READING TURNED TO ANOTHER STATE HANDS IT WHAT THE VIEW SHOWS, AT REST AND WITH NO FRAME: the view shows
    /// what it showed, so the host has nothing new to say - the render that turned it is enough.
    func testAReadingTurnedToAnotherStateIsHandedWhatItsViewShows() throws {
        let (runtime, model) = mounted(frames: false)
        XCTAssertEqual(model.width, 120)

        model.turned = true
        runtime.pump.turn()
        XCTAssertEqual(model.other, 120, "the state named now waits for a value the view already shows")
        XCTAssertFalse(clock.held, "nothing moves")
    }

    /// A VIEW THAT COMES TO SHOW NOTHING OF THE PROPERTY IS READ NOTHING: the width that waited in its window is
    /// let go as the description says a width no more.
    func testAViewThatComesToShowNothingIsReadNothing() throws {
        let (runtime, model) = mounted()
        XCTAssertEqual(model.paced, [120], "the first at once")

        model.span = 150
        frame(runtime)
        XCTAssertEqual(model.paced, [120], "inside the window")
        model.sized = false
        for _ in 0..<12 { frame(runtime) }

        XCTAssertEqual(model.paced, [120], "a width the bar shows no more was read as its window ended")
    }

    /// A VIEW READ BY KEY THAT IS MADE ANEW IS READ FROM ITS BEGINNING: the element that takes its place is asked
    /// what it shows, and its reading begins as any does - handed that, then what changes.
    func testAViewMadeAnewIsStillRead() throws {
        let (runtime, model) = mounted(frames: false)
        let before = try XCTUnwrap(runtime.tree.root?.first(id: .named("remade")))
        XCTAssertEqual(model.sizes, [12])

        model.selectable = true
        runtime.pump.turn()
        XCTAssertFalse(runtime.tree.root?.first(id: .named("remade")) === before, "the element was made anew")
        XCTAssertEqual(model.sizes, [12, 12], "a new element's reading begins with what it shows")

        model.big = true
        runtime.pump.turn()
        XCTAssertEqual(model.sizes, [12, 12, 16], "the size the description now says, read off the new element")
    }

    /// A USER'S MOVE BETWEEN FRAMES IS READ ONCE: the hand's report lands on the state and is read as it is
    /// shown, with no frame of the display between - and the frames after it repeat nothing.
    func testAUsersMoveBetweenFramesIsReadOnce() throws {
        let (runtime, model) = mounted()
        let thumb = try XCTUnwrap(runtime.tree.root?.first(id: .named("thumb")))
        XCTAssertEqual(model.read, [0.2])

        thumb.reportUserChange(.value, .valueChanged, .number(0.6), in: runtime)
        XCTAssertEqual(model.level, 0.6, "the state took the hand's value")
        XCTAssertEqual(model.read, [0.2, 0.6], "read as it is shown, before any frame of the display")

        frame(runtime)
        frame(runtime)
        XCTAssertEqual(model.read, [0.2, 0.6], "the frames after it read the same value no more")
    }

    /// A SCROLLER'S REST HEARD ON THE FRAME OF ITS LAST MOVE FINDS THE READING TAKEN: the move is read as it is
    /// said, so the handler of the rest - said after it in the same transaction - reads where the scroller stopped.
    func testAScrollersRestFindsItsLastReadingTaken() throws {
        let (runtime, model) = mounted(frames: false)
        let free = try XCTUnwrap(runtime.tree.root?.first(id: .named("free")))
        XCTAssertEqual(model.free, [Point(x: 0, y: 0)], "the first reading: where the scroller stands")

        hand.offset = Point(x: 0, y: 200)
        runtime.performUserTransaction {
            free.reportScrolled(from: Point(x: 0, y: 0), to: Point(x: 0, y: 200), in: runtime)
            free.send(.scrollStopped, [], in: runtime)
        }
        XCTAssertEqual(model.free.last, Point(x: 0, y: 200), "where the hand left it, which no state holds")
        XCTAssertEqual(model.atRest, [Point(x: 0, y: 200)], "the rest was heard with the last reading taken")
    }

    /// A VALUE THE USER SETS ON A CONTROL NO STATE CARRIES IS READ: the thumb's place is the control's own, nothing
    /// is reported and no frame comes - the reading is told as the user's change is said.
    func testAUsersChangeOfAControlWithNoStateIsRead() throws {
        let (runtime, model) = mounted(frames: false)
        let own = try XCTUnwrap(runtime.tree.root?.first(id: .named("own")))
        XCTAssertEqual(model.own, [0.4], "the first reading: what the description says")

        hand.value = 0.7
        own.reportUserChange(.value, .valueChanged, .number(0.7), in: runtime)
        XCTAssertEqual(model.own, [0.4, 0.7], "where the hand left the thumb")
        XCTAssertFalse(clock.held, "nothing moves")
    }

    /// A DESCRIBED CHANGE THAT TRAVELS IS READ ON ITS WAY: nothing of the panel's width is a state, and the
    /// reading still follows where the change has got it to.
    func testADescribedChangeThatTravelsIsReadOnItsWay() throws {
        let (runtime, model) = mounted()
        XCTAssertEqual(model.width, 120, "the first reading: the described width")

        model.law = .eased(.milliseconds(160), curve: .linear)
        model.wide = true
        var seen: [Double] = []
        for _ in 0..<14 {
            frame(runtime)
            seen.append(model.width)
        }

        XCTAssertEqual(model.width, 160)
        XCTAssertTrue(seen.contains { $0 > 123 && $0 < 157 }, "a width on the way was read: \(seen)")
    }

    /// WHAT THE NATIVE CONTROL HOLDS IS WHAT IS READ: a scroller sent past its reach stands at its end, and the
    /// reading says the end - while the state keeps where it was sent.
    func testAScrollerSentPastItsReachIsReadWhereItStands() throws {
        let (runtime, model) = mounted(reach: 1_500)

        model.offset = Point(x: 0, y: 5_000)
        for _ in 0..<40 { frame(runtime) }

        XCTAssertEqual(model.offset, Point(x: 0, y: 5_000), "the state keeps where it was sent")
        XCTAssertEqual(model.down, Point(x: 0, y: 1_500), "the reading is of the scroller, which reaches no further")
    }
}

/// Where the user's hand left the thumb of the slider no state carries; nil until it moved it.
@MainActor
private final class Hand {
    var value: Double?
    var offset = Point(x: 0, y: 0)
}

/// A native half that holds a scroller's offset within its reach, as a toolkit's scroller does, and a thumb where
/// the user's hand left it, and says so.
@MainActor
private final class ReachingView: NativeElement {
    weak var element: MountedElement?
    let reach: Double?
    let hand: Hand
    let presentsView = true

    init(_ element: MountedElement, reach: Double?, hand: Hand) {
        self.element = element
        self.reach = reach
        self.hand = hand
    }

    func measured(width: Double?, height: Double?) -> HostChildSize { HostChildSize(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: PropertyKey) -> MemberValue? {
        if property == .value, element?.id == .named("own"), let moved = hand.value { return .number(moved) }
        if property == .scrollOffset, element?.id == .named("free") { return hand.offset.memberValue }
        guard property == .scrollOffset, let reach, element?.type == .scrollView,
              let sent = element?.resolvedValue(.scrollOffset).flatMap(Point.init(memberValue:))
        else { return nil }
        return Point(x: sent.x, y: min(sent.y, reach)).memberValue
    }
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func deactivate() {}
    func releasePresentation() {}
    func frameNumbers() -> [Double]? { [0, 0, 300, 500, 0, 100, 0, 100] }
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}
}

/// What the page shows, what was read of it, and how its panel's size travels.
@MainActor
private final class Model {
    @State var level = 0.2
    @State var offset = Point.zero
    @State var down = Point.zero
    @State var width = 0.0
    @State var wide = false
    @State var law = MotionLaw.none
    @State var turned = false
    @State var other = 0.0
    @State var span = 120.0
    @State var sized = true
    @State var selectable = false
    @State var big = false
    var read: [Double] = []
    var sizes: [Double] = []
    var own: [Double] = []
    var free: [Point] = []
    var atRest: [Point] = []
    var paced: [Double] = []
}

@MainActor private var held = Model()

private struct ReadApplication: Application {
    var body: some Scene { WindowGroup { ReadPage() } }
}

private struct ReadPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$level)
                .motionLaw(.eased(.milliseconds(160), curve: .linear), for: model.$level)
                .samples(\.value) { model.read.append($0) }
                .id("thumb")
            VStack { Text("Panel") }
                .width(model.wide ? 160 : 120)
                .motionLaw(model.law, .size)
                .samples(\.width, into: model.turned ? model.$other : model.$width)
            (model.sized ? Rectangle().width(model.span) : Rectangle())
                .motionLaw(.none, .size)
                .samples(\.width, .every(.milliseconds(100))) { model.paced.append($0) }
            ScrollView { Text("Lines") }
                .scrollOffset(model.$offset)
                .samples(\.scrollOffset, into: model.$down)
            // A scroller no state carries, whose rest is heard.
            ScrollView { Text("More") }
                .samples(\.scrollOffset) { model.free.append($0) }
                .onScrollStopped { model.atRest.append(model.free.last ?? Point(x: -1, y: -1)) }
                .id("free")
            // A thumb no state carries: its place is the control's own.
            Slider(0.4).samples(\.value) { model.own.append($0) }.id("own")
            // A text is made anew as it turns selectable.
            Text("Remade")
                .font(.size(model.big ? 16 : 12))
                .isSelectable(model.selectable)
                .motionLaw(.none)
                .samples(\.fontSize) { model.sizes.append($0) }
                .id("remade")
        }
    }
}
