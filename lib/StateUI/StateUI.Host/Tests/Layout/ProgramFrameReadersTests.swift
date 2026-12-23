// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A layout's run moving its views has whoever reads a frame say where it stands again, whatever moved the run: a
/// cycle that stirred the layout, or a frame of its parameters' way, asked with no cycle of the core.
/// Design: docs/design/host/layout.md#asked-in-the-hosts-frame
@MainActor
final class ProgramFrameReadersTests: XCTestCase {
    private let bench = LayoutBench()

    /// A view whose frame is read.
    private final class Reader: ViewFrameReporter {
        func reportFrame() {}
    }

    /// A FRAME OF THE PARAMETERS' WAY HAS A FRAME'S READER SAY WHERE IT STANDS: each frame the run moved its views
    /// something was laid out to say, and a run at rest says nothing more.
    func testAFrameOfTheParametersWayTellsWhoeverReadsAFrame() throws {
        let phase = State(wrappedValue: 0.0)
        func tree() -> Node {
            Layout([0, 1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at in
                (0..<2).map { Placement(Rect(x: (Double($0) - at) * 100, y: 0, width: 10, height: 10)) }
            }
            .layoutBodies(LayoutBody.none)
            .motionLaw(.eased(.milliseconds(400)), for: phase.projectedValue)
            .node
        }
        // The pass after a frame says where the views stand, as the test does.
        bench.toolkit.laysOutAfterFrame = true
        bench.laid(tree)
        let runtime = try XCTUnwrap(bench.runtime)
        let reader = Reader()
        runtime.frames.follow(reader, of: try XCTUnwrap(bench.layout), reads: true)
        XCTAssertTrue(runtime.frames.reportLaidOut(), "read from now on")
        bench.cycle()
        XCTAssertFalse(runtime.frames.reportLaidOut(), "the run stands: nothing to say")

        phase.wrappedValue = 1
        bench.cycle()
        runtime.frames.reportLaidOut()
        for frame in 1...4 {
            let before = bench.placed[0].bounds.x
            bench.cycle()
            XCTAssertLessThan(bench.placed[0].bounds.x, before, "frame \(frame) of the way moved the views")
            XCTAssertTrue(runtime.frames.reportLaidOut(), "and whoever reads a frame says it (frame \(frame))")
        }

        bench.frames(60)
        XCTAssertEqual(bench.placed[0].bounds.x, -100, accuracy: 0.001, "at rest")
        runtime.frames.reportLaidOut()
        bench.cycle()
        XCTAssertFalse(runtime.frames.reportLaidOut(), "nothing moved: nothing to say")
    }

    /// A MIRRORED RUN'S VIEW ON ITS WAY IS READ WHERE IT WILL STAND: laid out right to left its place counts from the
    /// room's other edge, its destination as the numbers its toolkit holds.
    func testAMirroredRunsViewOnItsWayIsReadWhereItWillStand() throws {
        let (gap, at) = (State(wrappedValue: 100.0), State(wrappedValue: 0.0))
        let room = Rect(x: 0, y: 0, width: 300, height: 200)
        bench.laid({
            let apart = gap.wrappedValue
            return Layout([0, 1], parameters: at.projectedValue) { Text("\($0)") } placements: { _, _ in
                (0..<2).map { Placement(Rect(x: Double($0) * apart, y: 0, width: 10, height: 10)) }
            }
            .mirrorsRightToLeft(true)
            .layoutDirection(.rightToLeft)
            .node
        }, room: room)
        let layout = try XCTUnwrap(bench.layout)
        XCTAssertEqual(try XCTUnwrap(layout.placements).place(of: 1, in: room).x, 190, "a hundred from the right edge")

        gap.wrappedValue = 150
        bench.cycle()
        bench.cycle()
        let stands = try XCTUnwrap(layout.placements).place(of: 1, in: room)
        XCTAssertNotEqual(stands.x, 140, "on its way")
        let numbers = MountedElement.frameNumbers(
            place: stands, corner: Point(x: stands.x, y: 0), content: Point(x: 0, y: 0))
        let placed = layout.children[1].layoutFrame(from: numbers).frame
        XCTAssertEqual(placed[0], 140, accuracy: 1e-9, "a hundred and fifty from the right edge")
        XCTAssertEqual(placed[4], 140, accuracy: 1e-9, "its corner in the window with it")
    }
}
