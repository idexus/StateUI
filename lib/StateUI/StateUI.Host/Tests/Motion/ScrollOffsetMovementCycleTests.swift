// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A scroller's offset moved through its aim, through the real display cycle: the state bound to the scroller
/// travels on its channel, a handler awaiting one strip after another scrolls them in turn, and a scroller with no
/// offset bound is sent nothing.
@MainActor
final class ScrollOffsetMovementCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let glide = Motion.eased(.milliseconds(160), curve: .linear)

    private func mounted() -> (runtime: HostRuntime, model: Model) {
        let model = Model()
        held = model
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        Renderer.shared.setApplication(StripsApplication())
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

    /// How far down each bound strip stands, as its channel shows it, in the page's order.
    private func down(_ runtime: HostRuntime) -> [Double] {
        var strips: [MountedElement] = []
        func walk(_ element: MountedElement) {
            if element.type == .scrollView, element.driven[.scrollOffset] != nil { strips.append(element) }
            element.held.forEach(walk)
        }
        runtime.tree.root.map(walk)
        return strips.map { strip in
            strip.driven[.scrollOffset].flatMap { runtime.stateChannels.standing($0.state) }?.value.last ?? .nan
        }
    }

    /// THREE STRIPS SCROLL ONE AFTER ANOTHER: a handler sends each through its aim and waits for how it ends before
    /// the next - while one travels the ones after it stand, and each ends `.reached(.animated)` in turn.
    func testThreeStripsScrollOneAfterAnother() async throws {
        let (runtime, model) = mounted()
        XCTAssertEqual(runtime.stateChannels.count, 3)
        var ended: [MotionResult] = []
        var seen: [[Double]] = []

        let walking = Task { @MainActor in
            for strip in [model.first, model.second, model.third] {
                let run = try strip.move(\.scrollOffset, to: Point(x: 0, y: 160), self.glide)
                ended.append(try await run.result())
                seen.append(self.down(runtime))
            }
        }
        for _ in 0..<80 {
            guard ended.count < 3 else { break }
            await Task.yield()
            runtime.pump.turn()
            frame(runtime)
        }
        try await walking.value

        XCTAssertEqual(ended, [.reached(.animated), .reached(.animated), .reached(.animated)])
        XCTAssertEqual(seen, [[160, 0, 0], [160, 160, 0], [160, 160, 160]], "each began only as the one before ended")
        XCTAssertEqual([model.a, model.b, model.c].map(\.y), [160, 160, 160])
    }

    /// THE STRIP TRAVELS, IT DOES NOT JUMP: half the 160 milliseconds on it stands half way, on its channel.
    func testAStripMovedThroughItsAimTravels() throws {
        let (runtime, model) = mounted()

        let run = try model.first.move(\.scrollOffset, to: Point(x: 0, y: 160), glide)
        runtime.pump.turn()
        for _ in 0..<5 { frame(runtime) }

        XCTAssertEqual(down(runtime)[0], 80, accuracy: 12, "half way down")
        XCTAssertNil(run.outcome)
        XCTAssertEqual(model.a, Point(x: 0, y: 160), "the state holds the destination at once")
    }

    /// A SCROLLER WITH NO OFFSET BOUND IS SENT NOTHING: the movement never starts, and no channel opens for it.
    func testAScrollerWithNoOffsetBoundIsSentNothing() throws {
        let (runtime, model) = mounted()

        let run = try model.loose.move(\.scrollOffset, to: Point(x: 0, y: 160), glide)
        runtime.pump.turn()
        frame(runtime)

        XCTAssertEqual(run.outcome, .notStarted(.noReceiver))
        XCTAssertEqual(runtime.stateChannels.count, 3, "only the three bound strips have a channel")
        XCTAssertEqual(down(runtime), [0, 0, 0])
    }
}

/// Three offsets, a strip each, and a fourth strip nothing is bound to.
@MainActor
private final class Model {
    @State var a = Point.zero
    @State var b = Point.zero
    @State var c = Point.zero

    let first = Aim(ScrollView.self)
    let second = Aim(ScrollView.self)
    let third = Aim(ScrollView.self)
    let loose = Aim(ScrollView.self)
}

@MainActor private var held = Model()

private struct StripsApplication: Application {
    var body: some Scene { WindowGroup { StripsPage() } }
}

private struct StripsPage: View {
    var body: some View {
        let model = held

        VStack {
            ScrollView { Text("one") }.scrollOffset(model.$a).aim(model.first)
            ScrollView { Text("two") }.scrollOffset(model.$b).aim(model.second)
            ScrollView { Text("three") }.scrollOffset(model.$c).aim(model.third)
            ScrollView { Text("loose") }.aim(model.loose)
        }
    }
}
