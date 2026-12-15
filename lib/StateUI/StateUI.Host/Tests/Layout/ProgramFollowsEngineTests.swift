// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A layout whose arithmetic follows a state an engine works out: asked on the frame the engine wrote it on, with
/// what the engine wrote, whichever of the two is declared first.
/// Design: docs/design/host/runtime.md#a-frame-settles
@MainActor
final class ProgramFollowsEngineTests: XCTestCase {
    private let bench = LayoutBench()

    /// What the layout's arithmetic was handed of the engine's result, each time it was asked.
    private final class Asked {
        var with: [Double] = []
    }

    /// An engine working a spread out of a level, and a layout placing its view by that spread.
    private func tree(_ level: State<Double>, _ spread: State<Double>, _ asked: Asked, engineFirst: Bool) -> Node {
        let phase = State(wrappedValue: 0.0)
        let engine = Text("engine").engine(following: level.projectedValue) { _ in
            spread.wrappedValue = level.wrappedValue * 2
        }
        let layout = PlacementLayout([0], parameters: phase.projectedValue) { _ in Text("0") } placements: { _, _ in
            asked.with.append(spread.wrappedValue)
            return [Placement(Rect(x: spread.wrappedValue, y: 0, width: 10, height: 10))]
        }
        .following(spread.projectedValue)

        return VStack {
            if engineFirst { engine }
            layout
            if !engineFirst { engine }
        }.node
    }

    /// ON THE FRAME THE ENGINE WRITES ITS RESULT THE LAYOUT IS ASKED WITH IT, declared after the engine or before:
    /// declared before, its entry runs earlier in a cycle's order than the engine does, and the frame's settling
    /// round asks it; nothing is left for a turn between frames.
    func testALayoutFollowingAnEnginesResultIsAskedOnThatFrame() throws {
        for engineFirst in [true, false] {
            let (level, spread, asked) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0), Asked())
            bench.laid { self.tree(level, spread, asked, engineFirst: engineFirst) }
            let runtime = try XCTUnwrap(bench.runtime)
            asked.with.removeAll()

            level.wrappedValue = 3
            bench.clock.time += 16
            runtime.displayCycle.frame(now: bench.clock.time)

            XCTAssertEqual(asked.with.last, 6, "asked with this frame's result, the engine first: \(engineFirst)")
            XCTAssertEqual(bench.placed.first?.bounds.x, 6, "and its view placed by it")
            XCTAssertFalse(HostBoundary.cyclesAsked, "nothing waits for a turn, the engine first: \(engineFirst)")
        }
    }
}
