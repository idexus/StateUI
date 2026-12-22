// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// When a reading is delivered, through the real display cycle: of what its view shows on that frame - after the
/// frame is presented, never ahead of it - and, held back by its cadence, without a frame asked for meanwhile.
@MainActor
final class ReadingDeliveryCycleTests: XCTestCase {
    /// A host's toolkit, so its frames present what moves, as a toolkit's do.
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
    private var views: [ObjectIdentifier: ShowingView] = [:]

    private func mounted(
        _ cadence: Cadence, fade: Double = 1
    ) throws -> (runtime: HostRuntime, box: ShowingView, model: Model) {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Model(read: cadence, fade: fade)
        held = model
        Renderer.shared.setApplication(FadingApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { [unowned self] element in
            let view = ShowingView(element)
            views[ObjectIdentifier(element)] = view
            return view
        }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        frame(runtime)
        let box = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        return (runtime, try XCTUnwrap(views[ObjectIdentifier(box)]), model)
    }

    private func frame(_ runtime: HostRuntime, _ milliseconds: Double = 16) {
        clock.time += milliseconds
        runtime.pump.turn()
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// A READING IS OF WHAT ITS VIEW SHOWS: as each reading is written, the view already draws that value - the
    /// reading never runs a frame ahead of the view it reads.
    func testAReadingIsOfWhatItsViewShows() throws {
        let (runtime, box, model) = try mounted(.always)
        var taken: [(read: Double, drawn: Double?)] = []
        model.$shown.storage.keep = { read in taken.append((read, box.drawn[.opacity])) }

        _ = try XCTUnwrap(model.$fade.motionChannel).move(to: 0, .eased(.milliseconds(160), curve: .linear))
        for _ in 0..<14 { frame(runtime) }

        XCTAssertGreaterThan(taken.count, 5, "the readings of a movement of ten frames")
        for reading in taken {
            XCTAssertEqual(reading.drawn ?? .nan, reading.read, accuracy: 1e-9, "the reading ran ahead of its view")
        }
        XCTAssertEqual(model.shown, 0, "the last reading is where the view came to rest")
    }

    /// A MOVEMENT'S WAITER FINDS ITS LAST READING TAKEN: the reading of the frame a movement arrives on is
    /// delivered before the movement is answered.
    func testAMovementsWaiterFindsItsLastReadingTaken() throws {
        let (runtime, _, model) = try mounted(.always)
        let run = try XCTUnwrap(model.$fade.motionChannel).move(to: 0, .eased(.milliseconds(64), curve: .linear))
        var answeredAtTheLast: MotionResult??
        model.$shown.storage.keep = { read in if read == 0 { answeredAtTheLast = .some(run.resultSoFar) } }

        for _ in 0..<8 { frame(runtime) }

        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(answeredAtTheLast, .some(nil), "the movement was answered before its last reading was taken")
    }

    /// A NEW READING IS HANDED WHAT ITS VIEW SHOWS AT REST: mounted over a value that does not move, it is
    /// delivered that value once, on the first frame shown.
    func testANewReadingIsHandedWhatItsViewShowsAtRest() throws {
        let (runtime, _, model) = try mounted(.always, fade: 0.4)
        var taken: [Double] = []
        model.$shown.storage.keep = { taken.append($0) }

        XCTAssertEqual(model.shown, 0.4, "the reading of a view at rest")
        for _ in 0..<4 { frame(runtime) }
        XCTAssertEqual(taken, [], "and nothing more while nothing moves")
        XCTAssertFalse(clock.held)
    }

    /// A STATE AN ENGINE OF THE APPLICATION ANIMATES IS READ TOO: its samples are made in the core's own cycle, with
    /// no channel of the host's telling of them - the readings are taken all the same, each of what the view
    /// shows, and the last where it came to rest.
    func testAStateAnEngineAnimatesIsRead() throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        let model = Sprung()
        sprung = model
        Renderer.shared.setApplication(SprungApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { [unowned self] element in
            let view = ShowingView(element)
            views[ObjectIdentifier(element)] = view
            return view
        }, log: { _ in })
        runtime.toolkit = toolkit
        runtime.connectWindow()
        frame(runtime)
        var taken: [Double] = []
        model.$shown.storage.keep = { taken.append($0) }

        model.y = 100
        for _ in 0..<12 { frame(runtime) }

        XCTAssertEqual(taken.last, 100, "the last reading is where the engine brought it: \(taken)")
        XCTAssertGreaterThan(taken.count, 2, "the readings of the frames on the way")
        XCTAssertEqual(taken, taken.sorted(), "in the order the engine animated")
    }

    /// A READING HELD BACK BY ITS CADENCE ASKS FOR NO FRAME MEANWHILE: the first reading was the view at rest as it
    /// mounted, so the whole movement falls inside the window - nothing is delivered, and the clock is let go as
    /// the movement lands, one deadline armed for the window's end. There the clock is held for one frame, the
    /// last value arrives once, and the clock is let go again.
    func testAReadingHeldBackAsksForNoFrameMeanwhile() throws {
        let (runtime, _, model) = try mounted(.every(.seconds(10)))
        let mountedAt = clock.time
        var taken: [Double] = []
        model.$shown.storage.keep = { taken.append($0) }

        _ = try XCTUnwrap(model.$fade.motionChannel).move(to: 0, .eased(.milliseconds(32), curve: .linear))
        for _ in 0..<8 { frame(runtime) }

        XCTAssertEqual(taken, [], "the window holds the movement's readings back")
        XCTAssertFalse(clock.held, "a reading that waits ten seconds held the display's frames")
        // The window began with the first reading, on a frame soon after the mount.
        let wake = try XCTUnwrap(runtime.displayCycle.wake.time, "no wake was armed for the window's end")
        XCTAssertEqual(wake, mountedAt + 10_000, accuracy: 40, "ten seconds after the first reading")

        clock.time = wake
        runtime.displayCycle.wake.fire()
        XCTAssertTrue(clock.held, "the deadline asks for a frame")
        frame(runtime, 0)
        XCTAssertEqual(taken, [0], "the last value arrives, once, on the frame the deadline asked for")
        XCTAssertFalse(clock.held, "and the clock is let go again")
        XCTAssertNil(runtime.displayCycle.wake.time)
    }

    /// A MOVEMENT THAT BEGINS WHILE A READING WAITS TAKES THE WAKE'S PLACE: frames run again, so no deadline is
    /// kept beside them - the reading is taken by the first of those frames at or past its time.
    func testFramesThatRunAgainLetTheDeadlineGo() throws {
        let (runtime, _, model) = try mounted(.every(.seconds(1)))
        _ = try XCTUnwrap(model.$fade.motionChannel).move(to: 0.5, .eased(.milliseconds(32), curve: .linear))
        for _ in 0..<6 { frame(runtime) }
        XCTAssertNotNil(runtime.displayCycle.wake.time)

        _ = try XCTUnwrap(model.$fade.motionChannel).move(to: 0, .eased(.milliseconds(2_000), curve: .linear))
        frame(runtime)
        frame(runtime)
        XCTAssertTrue(clock.held, "the movement holds the clock")
        XCTAssertNil(runtime.displayCycle.wake.time, "a deadline was kept beside running frames")

        var taken: [Double] = []
        model.$shown.storage.keep = { taken.append($0) }
        for _ in 0..<70 { frame(runtime) }
        XCTAssertEqual(taken.count, 1, "one reading, as the window ended among the movement's frames: \(taken)")
    }
}

/// A native half that draws what its element says, as a toolkit does: the numbers it was last told to draw.
@MainActor
private final class ShowingView: NativeElement {
    weak var element: MountedElement?
    var drawn: [PropertyKey: Double] = [:]
    let presentsView = true

    init(_ element: MountedElement) { self.element = element }

    func measured(width: Double?, height: Double?) -> HostChildSize { HostChildSize(size: .zero, firstBaseline: nil) }
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { true }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { draw(changed) }
    func presentFrame(_ changed: Set<PropertyKey>) { draw(changed) }
    func deactivate() {}
    func releasePresentation() {}
    func frameNumbers() -> [Double]? { [0, 0, 300, 500, 0, 100, 0, 100] }
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}

    private func draw(_ changed: Set<PropertyKey>) {
        for property in changed { drawn[property] = element?.value(property)?.number }
    }
}

/// How opaque the box is, what was last read of it, and how often it is read.
@MainActor
private final class Model {
    @State var fade: Double
    @State var shown = 1.0
    let read: Cadence

    init(read: Cadence, fade: Double = 1) {
        self.read = read
        _fade = State(wrappedValue: fade)
    }
}

@MainActor private var held = Model(read: .always)

private struct FadingApplication: Application {
    var body: some Scene { WindowGroup { FadingPage() } }
}

private struct FadingPage: View {
    var body: some View {
        let model = held

        VStack {
            Rectangle()
                .opacity(model.$fade)
                .samples(\.opacity, into: model.$shown, model.read)
        }
    }
}

/// A number an engine of the application walks, twenty-five a frame, and what was last read of it.
@MainActor
private final class Sprung {
    @State var y = 0.0
    @State var shown = 0.0
}

@MainActor private var sprung = Sprung()

private struct SprungApplication: Application {
    var body: some Scene { WindowGroup { SprungPage() } }
}

private struct SprungPage: View {
    var body: some View {
        let model = sprung

        VStack {
            Rectangle()
                .translationY(model.$y)
                .engine(animating: model.$y) { _, motion in
                    let next = min(motion.value + 25, motion.destination)
                    if next == motion.destination {
                        motion.update(value: next, velocity: 0)
                        motion.finish()
                        return .wait
                    }
                    motion.update(value: next, velocity: 25)
                    return .again
                }
                .samples(\.translationY, into: model.$shown, .always)
        }
    }
}
