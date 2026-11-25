// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A command through the channel of a state an engine of the application animates, through the real display
/// cycle: with no animator registered it is refused before anything is written, `.none` puts the state there
/// once whether an animator stands or not, and a motion of its own is refused.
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

    /// NO ANIMATOR, AND A MOVEMENT IS REFUSED BEFORE ANYTHING IS WRITTEN: the state, its count of writes and the
    /// thumb stand as they did - where `.none` writes the destination once and the thumb is there.
    func testWithNoAnimatorAMovementIsRefusedAndNonePutsItThere() throws {
        let (runtime, model, thumb) = try mounted(animated: false)
        let channel = try XCTUnwrap(model.$drift.motionChannel, "a slider shows the state")
        let stamp = model.$drift.storage.stamp

        let refused = try channel.move(to: 0.8)
        XCTAssertEqual(refused.outcome, .notStarted(.noAnimator))
        XCTAssertEqual(model.drift, 0.2, "the destination stands")
        XCTAssertEqual(model.$drift.storage.stamp, stamp, "something was written")
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(thumb.number(.value), 0.2, "the thumb stands")

        let put = try channel.move(to: 0.8, .none)
        XCTAssertEqual(model.drift, 0.8)
        XCTAssertEqual(model.$drift.storage.stamp, stamp + 1, "written once")
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(put.outcome, .reached(.immediate(.motionDisabled)))
        XCTAssertEqual(thumb.number(.value), 0.8)
    }

    /// AN ANIMATOR REGISTERED, AND `.none` STILL PUTS THE STATE THERE ONCE - the animator is not asked - while a
    /// motion of the command's own is refused with nothing written, and a command naming none is the animator's.
    func testWithAnAnimatorNonePutsItThereAndAMotionOfItsOwnIsRefused() throws {
        let (runtime, model, thumb) = try mounted(animated: true)
        let channel = try XCTUnwrap(model.$drift.motionChannel)
        let stamp = model.$drift.storage.stamp

        let curved = try channel.move(to: 0.8, .eased(.milliseconds(200)))
        XCTAssertEqual(curved.outcome, .notStarted(.incompatibleAnimator))
        XCTAssertEqual(model.$drift.storage.stamp, stamp, "something was written")

        model.asked = 0
        let put = try channel.move(to: 0.8, .none)
        XCTAssertEqual(model.drift, 0.8)
        XCTAssertEqual(model.$drift.storage.stamp, stamp + 1, "written once")
        runtime.pump.turn()
        frame(runtime)
        XCTAssertEqual(put.outcome, .reached(.immediate(.motionDisabled)))
        XCTAssertEqual(thumb.number(.value), 0.8)
        XCTAssertEqual(model.asked, 0, "the animator was asked for a state put there at once")

        let handed = try channel.move(to: 0.4)
        runtime.pump.turn()
        for _ in 0..<4 { frame(runtime) }
        XCTAssertEqual(handed.outcome, .reached(.animated), "the animator finished it")
        XCTAssertEqual(thumb.number(.value), 0.4)
        XCTAssertTrue(model.asked > 0, "a command naming no motion is the animator's")
    }
}

/// The state the page shows, and whether an animator stands for it.
@MainActor
private final class Model {
    @State(animatedBy: .engine) var drift = 0.2
    let animated: Bool

    /// How many times the animator was asked.
    var asked = 0

    init(animated: Bool = false) { self.animated = animated }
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
                motion.finish()
                return .wait
            }
        } else {
            Slider(model.$drift)
        }
    }
}
