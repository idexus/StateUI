// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A settling round of a frame: at the frame's own instant, what was asked alone runs - what was written
/// latched, the conversions, an engine armed or stirred - and an engine going on of its own waits for the next
/// frame.
/// Design: docs/design/core/cycle.md#a-frame-settles
@MainActor
final class SettlingRoundTests: XCTestCase {
    private var board: CycleBoard { Renderer.shared.board }

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// ONLY WHAT WAS ASKED RUNS: an engine a write stirred runs, told how long it has been since it last ran and
    /// the frame's own count; one whose last answer was `.again` is left to the next frame, and still wants it.
    func testASettlingRoundRunsOnlyWhatWasAsked() {
        let (tick, step) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var going: [UInt64] = []
        var followed: [(count: UInt64, elapsed: Double)] = []
        let renders = Renders()
        renders.render(VStack {
            Text("going").engine(tracking: tick.projectedValue) { cycle in
                going.append(cycle.count)
                return .again
            }
            Text("follower").engine(following: step.projectedValue) { cycle in
                followed.append((cycle.count, cycle.elapsed))
            }
        }.node)
        board.cycle(now: 0, reducesMotion: false)
        board.cycle(now: 16, reducesMotion: false)
        XCTAssertEqual(going.count, 2, "it goes on, a frame at a time")
        XCTAssertEqual(followed.count, 1, "once, as its view was described")

        step.wrappedValue = 1
        XCTAssertTrue(Renderer.shared.cycleAsked(), "the write asks")
        let round = board.cycle(now: 16, reducesMotion: false, settling: true)

        XCTAssertEqual(going.count, 2, "an engine going on of its own waits for the next frame")
        XCTAssertEqual(followed.count, 2, "the one the write stirred ran")
        XCTAssertEqual(followed.last?.elapsed, 16, "told how long since it last ran")
        XCTAssertEqual(followed.last?.count, going.last, "in the frame's own cycle, by its count")
        XCTAssertTrue(round.awake, "the one going on still wants its frame")
        XCTAssertFalse(Renderer.shared.cycleAsked(), "and nothing asks any more")

        board.cycle(now: 32, reducesMotion: false)
        XCTAssertEqual(going.count, 3, "which it has")
        XCTAssertEqual(followed.count, 2)
        _ = renders
    }

    /// AN ENGINE GOING ON OF ITS OWN THAT A WRITE STIRRED IS NOT RUN A SECOND TIME ON ITS FRAME: what stirred it
    /// is noted, nothing asks any more, and it reads the write on the frame it has coming.
    func testAnEngineGoingOnIsNotRunTwiceOnItsFrame() {
        let step = State(wrappedValue: 0.0)
        var read: [Double] = []
        let renders = Renders()
        renders.render(Text("going").engine(tracking: step.projectedValue) { _ in
            read.append(step.wrappedValue)
            return .again
        }.node)
        board.cycle(now: 0, reducesMotion: false)
        board.cycle(now: 16, reducesMotion: false)
        XCTAssertEqual(read, [0, 0])

        step.wrappedValue = 7
        board.cycle(now: 16, reducesMotion: false, settling: true)
        XCTAssertEqual(read, [0, 0], "it ran on this frame already")
        XCTAssertFalse(Renderer.shared.cycleAsked(), "what stirred it is noted")

        board.cycle(now: 32, reducesMotion: false)
        XCTAssertEqual(read, [0, 0, 7], "and read on its next frame")
        _ = renders
    }

    /// WHAT WAS WRITTEN IS LATCHED AND PUBLISHED BY A SETTLING ROUND, and a conversion is worked out in it: a
    /// carried state written since the frame's cycle crosses to the host from the round.
    func testASettlingRoundLatchesAndConverts() throws {
        let source = State(wrappedValue: 1.0)
        let words = source.projectedValue.convert { "\(Int($0))" }
        let renders = Renders()
        renders.render(stack([Slider(source.projectedValue).node, Text(words).node]))
        board.cycle(now: 0, reducesMotion: false)
        _ = board.dirty()

        source.wrappedValue = 5
        let round = board.cycle(now: 0, reducesMotion: false, settling: true)

        XCTAssertGreaterThan(round.latched, 0, "the write was latched")
        XCTAssertEqual(words.wrappedValue, "5", "and the conversion worked out")
        XCTAssertFalse(board.dirty().isEmpty, "what it published crosses to the host")
        _ = renders
    }
}
