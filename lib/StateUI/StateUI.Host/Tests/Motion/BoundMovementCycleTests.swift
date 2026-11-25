// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Observation
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A movement sent through an aim to a property a state drives, through the real display cycle: every view showing
/// the state travels with the one aimed at, and the movement the aim answered ends as the shared one does.
@MainActor
final class BoundMovementCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let width = VisualElementContract.width.token

    private func mounted() throws -> (runtime: HostRuntime, model: Model, slider: MountedElement, bar: MountedElement) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(AimedBarApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()

        let root = try XCTUnwrap(runtime.tree.root)
        return (runtime, model, try XCTUnwrap(root.first(type: .slider)), try XCTUnwrap(root.first(type: .rectangle)))
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// THE THUMB GOES WITH THE BAR THE AIM STANDS ON, AND THE RESULT IS THE SHARED MOVEMENT'S: one channel, the
    /// binding's rule of 320 milliseconds - the call named no motion - and `.reached(.animated)` as both arrive.
    func testTheThumbGoesWithTheBarMovedThroughItsAim() throws {
        let (runtime, model, slider, bar) = try mounted()

        let run = try model.bar.move(\.width, to: 260)
        XCTAssertEqual(model.width, 260, "the state holds the destination at once")
        runtime.pump.turn()
        for _ in 0..<10 {
            frame(runtime)
            XCTAssertEqual(bar.number(width), slider.number(.value), "the thumb and the bar parted")
        }
        let half = try XCTUnwrap(slider.number(.value))
        XCTAssertEqual(half, 140 + 120 * 0.5, accuracy: 8, "half the rule's 320 milliseconds on: \(half)")
        XCTAssertNil(run.outcome, "under way")
        XCTAssertEqual(runtime.stateChannels.count, 1, "a second road for the bar")

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(bar.number(width), 260)
        XCTAssertEqual(slider.number(.value), 260)
        XCTAssertEqual(run.outcome, .reached(.animated))
    }

    /// A STOP THROUGH THE AIM STOPS EVERY VIEW OF THE STATE WHERE IT STANDS: the movement ends `.stopped`, and the
    /// state takes the value they stopped at.
    func testAStopThroughTheAimStopsEveryViewOfTheState() throws {
        let (runtime, model, slider, bar) = try mounted()
        let run = try model.bar.move(\.width, to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try model.bar.stop(\.width)
        runtime.pump.turn()
        frame(runtime)
        let stood = try XCTUnwrap(bar.number(width))

        XCTAssertEqual(run.outcome, .stopped)
        XCTAssertTrue(stood > 140 && stood < 260, "stopped on the way: \(stood)")
        XCTAssertEqual(slider.number(.value), stood, "the thumb stands with the bar")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(bar.number(width), stood, "and neither goes on")
        XCTAssertEqual(model.width, stood, "the state takes where they stopped")
    }

    /// A STOP AND THEN A MOVEMENT IN ONE BREATH: the movement the views showed ends `.stopped`, and the one sent
    /// after the stop travels from where they stood and ends as it arrives.
    func testAMovementSentAfterAStopInOneBreathTravelsAndIsAnswered() throws {
        let (runtime, model, slider, bar) = try mounted()
        let first = try model.bar.move(\.width, to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }

        try model.bar.stop(\.width)
        let second = try model.bar.move(\.width, to: 100)
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(first.outcome, .stopped)
        XCTAssertNil(second.outcome, "the movement sent after the stop is under way")

        for _ in 0..<30 { frame(runtime) }
        XCTAssertEqual(second.outcome, .reached(.animated))
        XCTAssertEqual(bar.number(width), 100)
        XCTAssertEqual(slider.number(.value), 100)
    }

    /// A MOVEMENT SENT AND STOPPED IN ONE BREATH NEVER BEGINS: it ends `.stopped`, and nothing travels. The host
    /// hears the two in their order, so the movement it was walking was taken by the one sent.
    func testAMovementSentAndStoppedAtOnceNeverBegins() throws {
        let (runtime, model, slider, bar) = try mounted()
        let first = try model.bar.move(\.width, to: 260)
        runtime.pump.turn()
        for _ in 0..<8 { frame(runtime) }
        let stood = try XCTUnwrap(bar.number(width))

        let second = try model.bar.move(\.width, to: 100)
        try model.bar.stop(\.width)
        runtime.pump.turn()
        for _ in 0..<12 { frame(runtime) }

        XCTAssertEqual(first.outcome, .superseded, "the movement the views showed was taken by the one sent")
        XCTAssertEqual(second.outcome, .stopped)
        XCTAssertEqual(bar.number(width), stood, "nothing traveled toward 100")
        XCTAssertEqual(slider.number(.value), stood)
        XCTAssertEqual(model.width, stood)
    }
}

extension BoundMovementCycleTests {
    /// A STOP ON A MODEL THAT TAKES ANOTHER VALUE THAN IT WAS HANDED ENDS ON THE VALUE THE MODEL TOOK: its setter
    /// runs once for the stop, the thumb stands at what the model holds, and nothing travels on.
    func testAStopEndsOnTheValueTheModelTook() throws {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(DialApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let thumb = try XCTUnwrap(runtime.tree.root?.first(type: .slider))

        let run = try model.thumb.move(\.value, to: 1, .eased(.milliseconds(400), curve: .linear))
        XCTAssertEqual(model.dial.sets, 1, "the movement's destination, once")
        runtime.pump.turn()
        for _ in 0..<9 { frame(runtime) }
        let stood = try XCTUnwrap(thumb.number(.value))
        XCTAssertNotEqual(stood, (stood * 10).rounded() / 10, "between two tenths: \(stood)")
        XCTAssertTrue(stood > 0.3 && stood < 0.7, "on its way: \(stood)")

        try model.thumb.stop(\.value)
        let took = model.dial.level
        XCTAssertEqual(took, (stood * 10).rounded() / 10, "the model holds the tenth nearest where it stood")
        XCTAssertEqual(model.dial.sets, 2, "its setter ran once for the stop")

        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.outcome, .stopped)
        XCTAssertEqual(thumb.number(.value), took, "the thumb stands at what the model took")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(thumb.number(.value), took, "and nothing travels on")
        XCTAssertEqual(model.dial.sets, 2)
    }
}

/// A model of the kind another package ships, which keeps its level to tenths.
@MainActor @Observable
private final class Dial {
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

/// The state the page shows and the aim on its bar.
@MainActor
private final class Model {
    @State var width = 140.0
    @State var dial = Dial()

    let bar = Aim(Rectangle.self)
    let thumb = Aim(Slider.self)
}

@MainActor private var held = Model()

private struct AimedBarApplication: Application {
    var body: some Scene { WindowGroup { AimedBarPage() } }
}

private struct AimedBarPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$width).minimum(100).maximum(300)
            Rectangle().width(model.$width).height(12).motion(.eased(.milliseconds(40))).aim(model.bar)
        }
        .motion(.eased(.milliseconds(320), curve: .linear), for: model.$width)
    }
}

private struct DialApplication: Application {
    var body: some Scene { WindowGroup { DialPage() } }
}

private struct DialPage: View {
    var body: some View {
        Slider(held.$dial.level).aim(held.thumb)
    }
}
