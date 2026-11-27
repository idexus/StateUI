// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A state's setter over a property a binding carries, through the real display cycle: the control shows the
// setter while the state holds, the binding's channel goes on beneath it for every other receiver, and the control
// joins the channel's sample as the state leaves.

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class CoveredPropertyCycleTests: XCTestCase {
    private let clock = WoundClock()

    private func mounted(_ model: Model) throws -> (runtime: HostRuntime, button: MountedElement, bar: MountedElement) {
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(ScaleApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        frame(runtime)
        let root = try XCTUnwrap(runtime.tree.root)
        return (runtime, try XCTUnwrap(root.first(type: .button)), try XCTUnwrap(root.first(type: .rectangle)))
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// The button pressed or let go, as its native control tells it.
    private func press(_ down: Bool, _ button: MountedElement, in runtime: HostRuntime) {
        runtime.performUserTransaction { button.send(down ? .pressed : .released, [], in: runtime) }
        runtime.pump.turn()
        frame(runtime)
    }

    /// PRESSED, THE BUTTON SHOWS ITS STATE'S SCALE, AND THE CHANNEL GOES ON: the bar beside it follows the channel,
    /// a movement under way is neither cut nor detached, and an engine sampling the state reads the channel.
    func testAPressedButtonShowsItsStatesScaleOverTheChannel() throws {
        let model = Model()
        let (runtime, button, bar) = try mounted(model)
        let channel = try XCTUnwrap(model.$scale.motionChannel)
        let run = try channel.move(to: 0.7, .eased(.milliseconds(160), curve: .linear))
        runtime.pump.turn()
        frame(runtime)

        press(true, button, in: runtime)
        XCTAssertEqual(model.states, ["Pressed"])
        XCTAssertEqual(button.number(.scale), 0.94, "the state's scale")
        for _ in 0..<4 { frame(runtime) }
        XCTAssertEqual(button.number(.scale), 0.94, "on every frame the channel moves")
        let shown = try XCTUnwrap(bar.number(.scale))
        XCTAssertLessThan(shown, 1, "the bar follows the channel")
        XCTAssertEqual(model.sampled.last ?? 0, shown, accuracy: 0.0001, "and the engine reads the channel")
        XCTAssertNil(run.resultSoFar, "the movement goes on beneath")
        XCTAssertNotNil(model.$scale.motionChannel, "the button is still a receiver")

        for _ in 0..<12 { frame(runtime) }
        XCTAssertEqual(run.resultSoFar, .reached(.animated), "the movement ends as it would")
        XCTAssertEqual(bar.number(.scale), 0.7)
        XCTAssertEqual(button.number(.scale), 0.94)

        press(false, button, in: runtime)
        XCTAssertEqual(button.number(.scale), 0.7, "let go, the button joins the channel where it stands")
    }

    /// WHAT A COVERED PROPERTY SETTLES AT IS THE STATE'S SETTER: no road a host paints at rest by reads the binding's
    /// destination beneath it.
    func testACoveredPropertySettlesAtTheStatesSetter() throws {
        let model = Model()
        let (runtime, button, _) = try mounted(model)
        _ = try XCTUnwrap(model.$scale.motionChannel).move(to: 0.7)
        runtime.pump.turn()
        press(true, button, in: runtime)

        XCTAssertNil(button.destination(.scale), "the binding's destination is under the setter")
        XCTAssertEqual(button.resolvedValue(.scale)?.number, 0.94)
    }

    /// A STOP WHILE THE BUTTON IS PRESSED TAKES THE CHANNEL'S VALUE, not the button's.
    func testAStopWhileCoveredTakesTheChannelsValue() throws {
        let model = Model()
        let (runtime, button, bar) = try mounted(model)
        press(true, button, in: runtime)
        let channel = try XCTUnwrap(model.$scale.motionChannel)
        _ = try channel.move(to: 0.5, .eased(.milliseconds(160), curve: .linear))
        runtime.pump.turn()
        for _ in 0..<4 { frame(runtime) }

        try channel.stop()
        let stood = try XCTUnwrap(bar.number(.scale))
        XCTAssertEqual(model.scale, stood, accuracy: 0.0001, "the model takes where the channel stood")
        XCTAssertNotEqual(model.scale, 0.94)
        XCTAssertEqual(button.number(.scale), 0.94)
    }
}

/// The scale a button and a bar share, and what an engine sampling it read.
@MainActor
private final class Model {
    @State var scale = 1.0
    var sampled: [Double] = []
    var states: [String] = []
}

@MainActor private var held = Model()

private struct ScaleApplication: Application {
    var body: some Scene { WindowGroup { ScalePage() } }
}

private struct ScalePage: View {
    var body: some View {
        let model = held

        VStack {
            Button("Hold").scale(model.$scale).controlState(.pressed) { $0.scale(0.94) }
                .onControlStateChanged { model.states.append($0.name) }
            Rectangle().width(40).height(10).scale(model.$scale)
                .engine(sampling: model.$scale) { _, sample in
                    model.sampled.append(sample.value)
                    return .wait
                }
        }
    }
}
