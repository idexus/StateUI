// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A command through the channel of a plain state, through the real display cycle: with no animator mounted the host
/// moves it; with one mounted, `.none` puts the state there once, a motion of its own is refused, and a command
/// naming none is the animator's.
@MainActor
final class ChannelAnimatorCycleTests: XCTestCase {
    private let clock = WoundClock()

    private func mounted(animated: Bool) throws -> (runtime: HostRuntime, model: Model, thumb: MountedElement) {
        let model = Model(animated: animated)
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(DriftApplication())
        let runtime = HostRuntime(clock: clock, reducesMotion: { false }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        return (runtime, model, try XCTUnwrap(runtime.tree.root?.first(type: .slider)))
    }

    private func frame(_ runtime: HostRuntime) {
        clock.time += 16
        runtime.displayCycle.frame(now: clock.time)
        runtime.pump.turn()
    }

    /// The waiter of the host's newest run of the model's state, while one animates it.
    private func hostRun(of model: Model, in runtime: HostRuntime) throws -> Int? {
        let image = try XCTUnwrap(model.$drift.storage.image)
        return runtime.stateChannels.standing(Renderer.shared.number(for: image))?.completion
    }

    /// NO ANIMATOR MOUNTED, AND THE HOST MOVES THE STATE: a movement of it is written once and animated by the host
    /// to the thumb's new place - nothing about the state says an engine.
    func testWithNoAnimatorTheHostMovesTheState() throws {
        let (runtime, model, thumb) = try mounted(animated: false)
        let channel = try XCTUnwrap(model.$drift.motionChannel, "a slider shows the state")
        let stamp = model.$drift.storage.stamp

        let run = try channel.move(to: 0.8)
        XCTAssertNil(run.resultSoFar, "the host has it")
        XCTAssertEqual(model.drift, 0.8)
        XCTAssertEqual(model.$drift.storage.stamp, stamp + 1, "written once")
        runtime.pump.turn()
        for _ in 0..<40 {
            guard run.resultSoFar == nil else { break }
            frame(runtime)
        }
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(thumb.number(.value), 0.8)
    }

    /// AN ANIMATOR REGISTERED, AND `.none` STILL PUTS THE STATE THERE ONCE - the animator is not asked - while a
    /// motion of the command's own is refused with nothing written, and a command naming none is the animator's.
    func testWithAnAnimatorNonePutsItThereAndAMotionOfItsOwnIsRefused() throws {
        let (runtime, model, thumb) = try mounted(animated: true)
        let channel = try XCTUnwrap(model.$drift.motionChannel)
        let stamp = model.$drift.storage.stamp

        let curved = try channel.move(to: 0.8, .eased(.milliseconds(200)))
        XCTAssertEqual(curved.resultSoFar, .notStarted(.incompatibleAnimator))
        XCTAssertEqual(model.$drift.storage.stamp, stamp, "something was written")

        model.asked = 0
        let put = try channel.move(to: 0.8, .none)
        XCTAssertEqual(model.drift, 0.8)
        XCTAssertEqual(model.$drift.storage.stamp, stamp + 1, "written once")
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(put.resultSoFar, .reached(.immediate(.motionDisabled)))
        XCTAssertEqual(thumb.number(.value), 0.8)
        XCTAssertEqual(model.asked, 0, "the animator was asked for a state put there at once")

        let handed = try channel.move(to: 0.4)
        runtime.pump.turn()
        for _ in 0..<4 { frame(runtime) }
        XCTAssertEqual(handed.resultSoFar, .reached(.animated), "the animator finished it")
        XCTAssertEqual(thumb.number(.value), 0.4)
        XCTAssertTrue(model.asked > 0, "a command naming no motion is the animator's")
    }

    /// THE ANIMATOR LEAVING, THROUGH THE DISPLAY CYCLE: its movement ends `.detached` once, the state and the thumb
    /// stand at the destination, and the next write is the host's to animate.
    func testTheAnimatorLeavingDetachesItsMovementAndTheHostAnimatesTheNext() throws {
        let (runtime, model, thumb) = try mounted(animated: true)
        model.endless = true
        let run = try XCTUnwrap(model.$drift.motionChannel).move(to: 0.8)
        runtime.pump.turn()
        for _ in 0..<3 { frame(runtime) }
        XCTAssertNil(run.resultSoFar, "the engine animates on")
        XCTAssertLessThan(thumb.number(.value) ?? 0.8, 0.8, "and the thumb shows its frames")

        model.animated = false
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .detached)
        XCTAssertEqual(model.drift, 0.8)
        XCTAssertEqual(thumb.number(.value), 0.8, "the thumb stands at the destination")

        model.drift = 0.3
        runtime.pump.turn()
        frame(runtime)
        XCTAssertNotEqual(thumb.number(.value), 0.3, "the host animates the next destination")
        for _ in 0..<40 { frame(runtime) }
        XCTAssertEqual(thumb.number(.value), 0.3)
    }

    /// AN ANIMATOR COMING WHILE THE HOST ANIMATES THE STATE: the host's movement ends once, `.superseded` - the engine
    /// took the state over - and the engine goes on from where the thumb stood.
    func testAnAnimatorComingDuringTheHostsMovementEndsItOnce() throws {
        let (runtime, model, thumb) = try mounted(animated: false)
        let run = try XCTUnwrap(model.$drift.motionChannel).move(to: 0.8, .eased(.milliseconds(1000)))
        runtime.pump.turn()
        for _ in 0..<5 { frame(runtime) }
        let stood = try XCTUnwrap(thumb.number(.value))
        XCTAssertGreaterThan(stood, 0.2)
        XCTAssertLessThan(stood, 0.8)

        model.endless = true
        model.animated = true
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .superseded, "the engine took the state over")
        let first = try XCTUnwrap(thumb.number(.value))
        XCTAssertEqual(first, stood + 0.01, accuracy: 0.02, "the engine went on from where the thumb stood")
        for _ in 0..<5 { frame(runtime) }
        XCTAssertNil(try hostRun(of: model, in: runtime), "no run of the host is left to answer it again")
    }

    /// AN ANIMATOR THAT WAITS, COMING WHILE THE HOST ANIMATES THE STATE, TAKES IT OVER ALL THE SAME: the host's
    /// movement ends `.superseded` and the thumb stands where it stood - the host animates no more of it.
    func testAWaitingAnimatorComingDuringTheHostsMovementStopsTheHost() throws {
        let (runtime, model, thumb) = try mounted(animated: false)
        let run = try XCTUnwrap(model.$drift.motionChannel).move(to: 0.8, .eased(.milliseconds(1000)))
        runtime.pump.turn()
        for _ in 0..<5 { frame(runtime) }
        let stood = try XCTUnwrap(thumb.number(.value))

        model.waits = true
        model.animated = true
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(run.resultSoFar, .superseded, "the engine took the state over")
        for _ in 0..<10 { frame(runtime) }
        XCTAssertEqual(try XCTUnwrap(thumb.number(.value)), stood, accuracy: 0.02, "the host animates no more of it")
        let standing = try XCTUnwrap(thumb.number(.value))
        XCTAssertEqual(try XCTUnwrap(thumb.destination(.value)?.number), standing, accuracy: 0.000_1,
                       "nor heads anywhere it animated")
        XCTAssertNil(try hostRun(of: model, in: runtime), "no run of the host is left to answer it again")
    }
}

/// The state the page shows, and whether an animator stands for it - one that finishes at once, or one that
/// animates on and never finishes.
@MainActor
private final class Model {
    @State var drift = 0.2
    @State var animated: Bool
    var endless = false
    var waits = false

    /// How many times the animator was asked.
    var asked = 0

    init(animated: Bool = false) { _animated = State(wrappedValue: animated) }
}

@MainActor private var held = Model()

private struct DriftApplication: Application {
    var body: some Scene { WindowGroup { DriftPage() } }
}

private struct DriftPage: View {
    var body: some View {
        let model = held

        if model.animated {
            Slider(model.$drift).engine(animating: model.$drift) { _, motion in
                model.asked += 1
                guard !model.waits else { return .wait }
                guard model.endless else {
                    motion.finish()
                    return .wait
                }
                motion.update(value: motion.value + 0.01, velocity: 0.6)
                return .again
            }
        } else {
            Slider(model.$drift)
        }
    }
}
