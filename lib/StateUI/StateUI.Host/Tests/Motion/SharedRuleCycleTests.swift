// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// One binding, one movement, through the real display cycle: every view the binding is handed to shows the same
/// value on the same frame, under the rule a view declares for the binding.
@MainActor
final class SharedRuleCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let width = VisualElementContract.width.token

    private func mounted() throws -> (runtime: HostRuntime, model: Model) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(BarApplication())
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

    /// THE THUMB AND THE BAR GO TOGETHER UNDER THE RULE, AND A BAR THAT JOINS HALF WAY STANDS WHERE THEY DO: one
    /// channel, the declared 320 milliseconds - not the state's own motion - and the late bar never at the start
    /// nor at the destination.
    func testTheThumbAndTheBarGoTogetherAndALateBarJoinsWhereTheyStand() throws {
        let (runtime, model) = try mounted()
        let root = try XCTUnwrap(runtime.tree.root)
        let slider = try XCTUnwrap(root.first(type: .slider))
        let bar = try XCTUnwrap(root.first(type: .rectangle))
        XCTAssertEqual(runtime.stateChannels.count, 1)

        model.width = 260
        runtime.pump.turn()
        for _ in 0..<10 {
            frame(runtime)
            XCTAssertEqual(bar.number(width), slider.number(.value), "the thumb and the bar parted")
        }
        let half = try XCTUnwrap(slider.number(.value))
        XCTAssertEqual(half, 140 + 120 * 0.5, accuracy: 8, "half the rule's 320 milliseconds on: \(half)")

        model.second = true
        runtime.pump.turn()
        frame(runtime)
        let bars = runtime.tree.root?.every(.rectangle) ?? []
        XCTAssertEqual(bars.count, 2)
        XCTAssertEqual(runtime.stateChannels.count, 1, "the late bar joined the channel that runs")
        XCTAssertEqual(bars.last?.number(width), slider.number(.value), "and stands where the others do")
        XCTAssertTrue((bars.last?.number(width) ?? 0) > half && (bars.last?.number(width) ?? 0) < 260)

        for _ in 0..<20 { frame(runtime) }
        XCTAssertEqual(bars.map { $0.number(width) }, [260, 260])
        XCTAssertEqual(slider.number(.value), 260)
    }

    /// A PLACE THAT COMES TO DISAGREE ENDS THE MOVEMENT SUPERSEDED, ITS TARGET PUT: every view stands at the
    /// destination on the next frame, and the waiter hears it once.
    func testAPlaceThatComesToDisagreeEndsTheMovementSuperseded() throws {
        let (runtime, model) = try mounted()
        let slider = try XCTUnwrap(runtime.tree.root?.first(type: .slider))

        let run = model.$width.journey.move(to: 260)
        runtime.pump.turn()
        for _ in 0..<6 { frame(runtime) }
        XCTAssertNil(run.outcome)
        XCTAssertTrue((slider.number(.value) ?? 0) < 260)

        model.differs = true
        runtime.pump.turn()
        frame(runtime)

        XCTAssertEqual(slider.number(.value), 260, "put where it was bound")
        XCTAssertEqual(run.outcome, .superseded)
        XCTAssertEqual(model.$width.journey.move(to: 140).outcome, .notStarted(.conflictingMotion))
    }
}

private extension MountedElement {
    /// Every element of `type` in this subtree, this one first, in the tree's order.
    func every(_ type: NodeType) -> [MountedElement] {
        (self.type == type ? [self] : []) + held.flatMap { $0.every(type) }
    }
}

/// The state the page shows, whether a second bar stands, and whether a second place declares another motion.
@MainActor
private final class Model {
    @State(motion: .eased(.milliseconds(2_000), curve: .linear)) var width = 140.0
    @State var second = false
    @State var differs = false
}

@MainActor private var held = Model()

private struct BarApplication: Application {
    var body: some Scene { WindowGroup { BarPage() } }
}

private struct BarPage: View {
    var body: some View {
        let model = held

        VStack {
            Slider(model.$width).minimum(100).maximum(300)
            Rectangle().width(model.$width).height(12)
            if model.second {
                Rectangle().width(model.$width).height(12)
            }
            if model.differs {
                Text("Another place").motionLaw(.eased(.milliseconds(40)), for: model.$width)
            }
        }
        .motionLaw(.eased(.milliseconds(320), curve: .linear), for: model.$width)
    }
}
