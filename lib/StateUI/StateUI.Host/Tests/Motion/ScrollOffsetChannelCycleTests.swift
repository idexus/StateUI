// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A scroller's offset commanded through its binding's channel, through the real display cycle: the state bound to
/// the scroller travels, and a handler awaiting one strip after another scrolls them in turn.
@MainActor
final class ScrollOffsetChannelCycleTests: XCTestCase {
    private let clock = WoundClock()
    private let glide = MotionLaw.eased(.milliseconds(160), curve: .linear)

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

    /// How far down each strip stands, as its channel shows it, in the page's order.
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

    /// THREE STRIPS SCROLL ONE AFTER ANOTHER: a handler asks each offset for its channel, sends it and waits for
    /// how it ends before the next - while one travels the ones after it stand.
    func testThreeStripsScrollOneAfterAnother() async throws {
        let (runtime, model) = mounted()
        XCTAssertEqual(runtime.stateChannels.count, 3)
        var ended: [MotionResult] = []
        var seen: [[Double]] = []

        let walking = Task { @MainActor in
            for offset in [model.$a, model.$b, model.$c] {
                guard let channel = offset.motionChannel else { return XCTFail("a strip shows each offset") }
                let run = try channel.move(to: Point(x: 0, y: 160), self.glide)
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
    func testAStripSentThroughItsChannelTravels() throws {
        let (runtime, model) = mounted()

        let run = try XCTUnwrap(model.$a.motionChannel).move(to: Point(x: 0, y: 160), glide)
        runtime.pump.turn()
        for _ in 0..<5 { frame(runtime) }

        XCTAssertEqual(down(runtime)[0], 80, accuracy: 12, "half way down")
        XCTAssertNil(run.resultSoFar)
        XCTAssertEqual(model.a, Point(x: 0, y: 160), "the state holds the destination at once")
    }
}

/// Three offsets, a strip each.
@MainActor
private final class Model {
    @State var a = Point.zero
    @State var b = Point.zero
    @State var c = Point.zero
}

@MainActor private var held = Model()

private struct StripsApplication: Application {
    var body: some Scene {
        WindowGroup {
            HStack {
                ScrollView { Text("first") }.scrollOffset(held.$a)
                ScrollView { Text("second") }.scrollOffset(held.$b)
                ScrollView { Text("third") }.scrollOffset(held.$c)
            }
        }
    }
}
