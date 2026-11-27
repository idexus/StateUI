// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A movement commanded through a binding's channel, through the real display cycle: every view showing the state
/// travels together on the one host channel, and the movement the channel answered ends as that channel's does.
@MainActor
final class MotionChannelCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let width = VisualElementContract.width.token
    private let scale = VisualElementContract.scale.token

    private func mounted(
        _ application: some Application = ChannelApplication()
    ) -> (runtime: HostRuntime, model: Model) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(application)
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, model)
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// THE THUMB GOES WITH THE BAR, AND THE RESULT IS THE SHARED MOVEMENT'S: one channel, the binding's law of 320
    /// milliseconds - the command named no motion - and `.reached(.animated)` as both arrive.
    func testTheChannelMovesTheBarAndTheThumbTogether() throws {
        let (runtime, model) = mounted()
        let root = try XCTUnwrap(runtime.tree.root)
        let (slider, bar) = (try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
        let channel = try XCTUnwrap(model.$width.motionChannel, "two views show the width")

        let run = try channel.move(to: 260)
        XCTAssertEqual(model.width, 260, "the state holds the destination at once")
        runtime.pump.turn()
        for _ in 0..<10 {
            frame(runtime)
            XCTAssertEqual(bar.number(width), slider.number(.value), "the thumb and the bar parted")
        }
        let half = try XCTUnwrap(slider.number(.value))
        XCTAssertEqual(half, 140 + 120 * 0.5, accuracy: 8, "half the law's 320 milliseconds on: \(half)")
        XCTAssertNil(run.resultSoFar, "under way")
        XCTAssertEqual(runtime.stateChannels.count, 2, "the width's channel and the caption's, no second for the bar")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(bar.number(width), 260)
        XCTAssertEqual(slider.number(.value), 260)
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
    }

    /// A STOP THROUGH THE CHANNEL STOPS EVERY VIEW OF THE STATE WHERE IT STANDS: the movement ends `.stopped`, and
    /// the state takes the value they stopped at.
    func testAStopThroughTheChannelStopsEveryViewOfTheState() throws {
        let (runtime, model) = mounted()
        let root = try XCTUnwrap(runtime.tree.root)
        let (slider, bar) = (try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
        let channel = try XCTUnwrap(model.$width.motionChannel)
        let run = try channel.move(to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try channel.stop()
        runtime.pump.turn()
        frame(runtime)
        let stood = try XCTUnwrap(bar.number(width))

        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertTrue(stood > 140 && stood < 260, "stopped on the way: \(stood)")
        XCTAssertEqual(slider.number(.value), stood, "the thumb stands with the bar")
        XCTAssertEqual(model.width, stood, "the state took where they stood")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(bar.number(width), stood, "and nothing travels on")
    }

    /// ONE VIEW'S IMPULSE GOES OUT AND BACK THROUGH ITS CHANNEL: a state one caption alone shows is commanded the
    /// same way, the second movement begun as the first is heard to have arrived.
    func testOneViewsImpulseGoesOutAndBackThroughItsChannel() throws {
        let (runtime, model) = mounted()
        let caption = try XCTUnwrap(runtime.tree.root?.first(type: .text))
        let channel = try XCTUnwrap(model.$hint.motionChannel, "one view shows the scale")

        let up = try channel.move(to: 1.08, .eased(.milliseconds(96), curve: .linear))
        runtime.pump.turn()
        for _ in 0..<3 { frame(runtime) }
        let rising = try XCTUnwrap(caption.number(scale))
        XCTAssertTrue(rising > 1 && rising < 1.08, "on its way up: \(rising)")
        for _ in 0..<6 { frame(runtime) }
        XCTAssertEqual(up.resultSoFar, .reached(.animated))
        XCTAssertEqual(caption.number(scale), 1.08)

        let down = try channel.move(to: 1, .eased(.milliseconds(96), curve: .linear))
        runtime.pump.turn()
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(down.resultSoFar, .reached(.animated))
        XCTAssertEqual(caption.number(scale), 1)
        XCTAssertEqual(model.hint, 1)
    }

    /// THE VIEW LEAVING ENDS ITS MOVEMENT DETACHED, ONCE: the last view showing the state gone, the channel is
    /// gone with it - none to ask for, none on the host - and the state stands at the destination it was sent to.
    func testTheLastViewLeavingEndsItsMovementDetached() throws {
        let (runtime, model) = mounted()
        let channel = try XCTUnwrap(model.$hint.motionChannel)
        let run = try channel.move(to: 1.08, .eased(.milliseconds(400), curve: .linear))
        runtime.pump.turn()
        for _ in 0..<4 { frame(runtime) }
        XCTAssertNil(run.resultSoFar, "under way")

        model.captioned = false
        runtime.pump.turn()
        frame(runtime)

        XCTAssertEqual(run.resultSoFar, .detached)
        XCTAssertNil(model.$hint.motionChannel, "nothing shows the scale any more")
        XCTAssertEqual(runtime.stateChannels.count, 1, "the width's channel alone")
        XCTAssertEqual(model.hint, 1.08, "the destination the state was sent to stands")
    }
}

extension MotionChannelCycleTests {
    /// A STOP, AND IN THE SAME TURN A MOVEMENT TO WHERE IT STOPPED, ON A STATE OF ONE NUMBER: the movement stopped
    /// hears `.stopped`, and the one sent is there already.
    func testAStopThenAMovementToWhereItStoppedOnOneNumber() throws {
        let (runtime, model) = mounted()
        let bar = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let channel = try XCTUnwrap(model.$width.motionChannel)
        let run = try channel.move(to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try channel.stop()
        let stood = model.width
        XCTAssertTrue(stood > 140 && stood < 260, "stopped on the way: \(stood)")
        let again = try channel.move(to: stood)
        runtime.pump.turn()
        frame(runtime)

        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(again.resultSoFar, .reached(.immediate(.alreadyAtDestination)))
        XCTAssertEqual(bar.number(width), stood)
    }

    /// A STOP AND THEN A MOVEMENT IN ONE BREATH: the movement the views showed ends `.stopped`, and the one sent
    /// after the stop travels from where they stood and ends as it arrives.
    func testAMovementSentAfterAStopInOneBreathTravelsAndIsAnswered() throws {
        let (runtime, model) = mounted()
        let root = try XCTUnwrap(runtime.tree.root)
        let (slider, bar) = (try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
        let channel = try XCTUnwrap(model.$width.motionChannel)
        let first = try channel.move(to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try channel.stop()
        let second = try channel.move(to: 100)
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(first.resultSoFar, .stopped)
        XCTAssertNil(second.resultSoFar, "the movement sent after the stop is under way")

        for _ in 0..<30 { frame(runtime) }
        XCTAssertEqual(second.resultSoFar, .reached(.animated))
        XCTAssertEqual(bar.number(width), 100)
        XCTAssertEqual(slider.number(.value), 100)
    }

    /// A MOVEMENT SENT AND STOPPED IN ONE BREATH NEVER TRAVELS: it ends `.stopped` where the views stood, having
    /// taken the movement they were showing.
    func testAMovementSentAndStoppedAtOnceNeverTravels() throws {
        let (runtime, model) = mounted()
        let bar = try XCTUnwrap(runtime.tree.root?.first(type: .rectangle))
        let channel = try XCTUnwrap(model.$width.motionChannel)
        let first = try channel.move(to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }
        let stood = try XCTUnwrap(bar.number(width))

        let second = try channel.move(to: 100)
        try channel.stop()
        runtime.pump.turn()
        for _ in 0..<12 { frame(runtime) }

        XCTAssertEqual(first.resultSoFar, .superseded, "the movement the views showed was taken by the one sent")
        XCTAssertEqual(second.resultSoFar, .stopped)
        XCTAssertEqual(bar.number(width), stood, "nothing traveled toward 100")
    }

    /// A STOP ON A MODEL THAT TAKES ANOTHER VALUE THAN IT WAS HANDED ENDS ON THE VALUE THE MODEL TOOK: its setter
    /// runs once for the stop, the thumb stands at what the model holds, and nothing travels on.
    func testAStopEndsOnTheValueTheModelTook() throws {
        let (runtime, model) = mounted(TenthsApplication())
        let thumb = try XCTUnwrap(runtime.tree.root?.first(type: .slider))
        let channel = try XCTUnwrap(model.$tenths.level.motionChannel)

        let run = try channel.move(to: 1, .eased(.milliseconds(400), curve: .linear))
        XCTAssertEqual(model.tenths.sets, 1, "the movement's destination, once")
        runtime.pump.turn()
        for _ in 0..<9 { frame(runtime) }
        let stood = try XCTUnwrap(thumb.number(.value))
        XCTAssertNotEqual(stood, (stood * 10).rounded() / 10, "between two tenths: \(stood)")

        try channel.stop()
        let took = model.tenths.level
        XCTAssertEqual(took, (stood * 10).rounded() / 10, "the model holds the tenth nearest where it stood")
        XCTAssertEqual(model.tenths.sets, 2, "its setter ran once for the stop")

        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(thumb.number(.value), took, "the thumb stands at what the model took")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(thumb.number(.value), took, "and nothing travels on")
        XCTAssertEqual(model.tenths.sets, 2)
    }

    /// ONE OF SEVERAL VIEWS LEAVING LEAVES THE MOVEMENT TO THE REST: of a state and of a field, the movement
    /// arrives, and the handle taken before goes on commanding.
    func testOneOfSeveralViewsLeavingLeavesTheMovementToTheRest() throws {
        let (runtime, model) = mounted(SeveralApplication())
        let whole = try XCTUnwrap(model.$width.motionChannel, "a slider and a bar show the width")
        let field = try XCTUnwrap(model.$draft.progress.motionChannel, "a slider and a bar show the field")
        let (wide, far) = (try whole.move(to: 260), try field.move(to: 0.9, .eased(.milliseconds(320), curve: .linear)))
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        model.barred = false
        runtime.pump.turn()
        frame(runtime)
        XCTAssertNil(wide.resultSoFar, "the slider still shows the width")
        XCTAssertNil(far.resultSoFar, "the slider still shows the field")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(wide.resultSoFar, .reached(.animated))
        XCTAssertEqual(far.resultSoFar, .reached(.animated))

        try whole.move(to: 200)
        try field.move(to: 0.5)
        XCTAssertEqual(model.width, 200, "the handle taken before the bar left")
        XCTAssertEqual(model.draft.progress, 0.5)
    }

    /// THE MODEL EXCHANGED AND BACK - A, B, A - LEAVES THE FIRST HANDLE STANDING FOR NOTHING: at each step it
    /// refuses a movement and a stop with neither model's setter run, the exchange made in the same turn as the
    /// command too, and a handle asked for again moves the model that stands.
    func testAHandleTakenBeforeItsModelWasExchangedRefuses() throws {
        let (runtime, model) = mounted(DialApplication())
        let thumb = try XCTUnwrap(runtime.tree.root?.first(type: .slider))
        let (first, second) = (model.dial, Dial())
        let kept = try XCTUnwrap(model.$dial.level.motionChannel, "a slider shows the level")

        func refused(_ when: String) throws {
            XCTAssertEqual(try kept.move(to: 0.9).resultSoFar, .notStarted(.noConsumer), when)
            XCTAssertThrowsError(try kept.stop(), when) { error in
                guard case StateUIError.notPerformed = error else { return XCTFail("\(error) \(when)") }
            }
            XCTAssertEqual([first.sets, second.sets], [0, 0], when)
        }

        model.dial = second
        try refused("in the turn the model was exchanged")
        runtime.pump.turn()
        frame(runtime)
        try refused("with another model behind the field")

        model.dial = first
        runtime.pump.turn()
        frame(runtime)
        try refused("with the first model back")

        let fresh = try XCTUnwrap(model.$dial.level.motionChannel)
        let run = try fresh.move(to: 0.9, .eased(.milliseconds(96), curve: .linear))
        XCTAssertEqual([first.sets, second.sets], [1, 0], "the model that stands, once")
        runtime.pump.turn()
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(thumb.number(.value), 0.9)
    }
}

/// A model of the kind another package ships, which counts what its level is set to.
@MainActor @Observable
private final class Dial {
    private var kept = 0.2
    @ObservationIgnored var sets = 0

    var level: Double {
        get { kept }
        set {
            sets += 1
            kept = newValue
        }
    }
}

/// A model of the kind another package ships, which keeps its level to tenths.
@MainActor @Observable
private final class Tenths {
    private var kept = 0.2
    @ObservationIgnored var sets = 0

    var level: Double {
        get { kept }
        set {
            sets += 1
            kept = (newValue * 10).rounded() / 10
        }
    }
}

private struct TenthsApplication: Application {
    var body: some Scene { WindowGroup { Slider(held.$tenths.level) } }
}

/// A record one field of which two views show.
private struct Draft {
    var title = "Draft"
    var progress = 0.2
}

/// The state the page shows.
@MainActor
private final class Model {
    @State var width = 140.0
    @State var hint = 1.0
    @State var captioned = true
    @State var dial = Dial()
    @State var draft = Draft()
    @State var barred = true
    @State var tenths = Tenths()
}

private struct SeveralApplication: Application {
    var body: some Scene { WindowGroup { SeveralPage() } }
}

private struct SeveralPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$width).minimum(100).maximum(300)
            Slider(model.$draft.progress)
            if model.barred {
                Rectangle().width(model.$width).height(12)
                Rectangle().opacity(model.$draft.progress).height(12)
            }
        }
        .motionLaw(.eased(.milliseconds(320), curve: .linear), for: model.$width)
    }
}

private struct DialApplication: Application {
    var body: some Scene { WindowGroup { Slider(held.$dial.level) } }
}

@MainActor private var held = Model()

private struct ChannelApplication: Application {
    var body: some Scene { WindowGroup { ChannelPage() } }
}

private struct ChannelPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$width).minimum(100).maximum(300)
            Rectangle().width(model.$width).height(12)
            if model.captioned { Text("Preview").scale(model.$hint) }
        }
        .motionLaw(.eased(.milliseconds(320), curve: .linear), for: model.$width)
    }
}
