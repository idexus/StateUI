// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A surface proposing an operation for each point: what the host hears decides the end - released or cancelled -
/// and the point where; what the surface proposed a turn before never does.
@MainActor
final class LocalDropProposalTests: XCTestCase {
    private struct Note: Equatable { let number: Int }
    private let area = LocalDrag<Note>()
    private let preview = State<Int?>(wrappedValue: nil)
    private var performed: [Int] = []
    private var runtime: HostRuntime!

    override func setUp() async throws {
        Renderer.shared.setApplication(OneWindowApplication { [self] in
            ZStack {
                Text("note").id("source").dragValue(Note(number: 7), in: self.area)
            }
            // The left half of the surface takes the note, in columns 80 points wide; the right half refuses it.
            .onLocalDrop(in: self.area, proposing: { $0.at.x < 160 ? Int($0.at.x / 80) : nil },
                         preview: self.preview.projectedValue) { [self] in performed.append($0) }
            .id("area")
        })
        runtime = .still()
        runtime.connectWindow()
        runtime.pump.turn()
        for (id, x, y, width, height) in [("source", 145.0, 250.0, 20.0, 20.0), ("area", 100, 200, 320, 180)] {
            let element = try XCTUnwrap(runtime.tree.root?.first(id: .named(id)))
            (element.native as? NoView)?.frame = [0, 0, width, height, x, y, x, y]
        }
    }

    /// Given a release, the point decides: moved from a refused point to one taken and let go there before a turn
    /// showed it taken, the release performs once, what the point proposes.
    func testALiftOverATakenPointBeforeATurnShowedItPerformsOnce() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.valueDragged(.began, at: Point(x: 145, y: 250)), in: runtime)
        source.hear(.valueDragged(.changed, at: Point(x: 345, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertNil(preview.wrappedValue, "the right half refuses")
        source.hear(.valueDragged(.changed, at: Point(x: 195, y: 250)), in: runtime)
        source.hear(.valueDragged(.ended, at: Point(x: 195, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(performed, [1])
        XCTAssertNil(preview.wrappedValue)
    }

    /// The surface refuses the value a turn after it is dragged over a refused point, takes it again over a taken one,
    /// and once the drag ends.
    func testTheSurfaceRefusesWhereItsProposalRefuses() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        let area = try XCTUnwrap(runtime.tree.root?.first(id: .named("area")))
        // What the next frame presents of the member: the value of the state carrying it (a still runtime presents no
        // frame of its own).
        let refuses = { [self] () -> Bool in
            guard let attachment = area.driven[ZStackContract.localDropRefused.token],
                  let carried = runtime.tree.core.value(for: attachment) else { return false }
            return LocalDropAnswer.refuses(carried.memberValue(as: attachment.laneKind)?.bool)
        }
        XCTAssertNotNil(area.driven[ZStackContract.localDropRefused.token], "the member follows a state")
        XCTAssertFalse(refuses(), "before any drag")
        source.hear(.valueDragged(.began, at: Point(x: 145, y: 250)), in: runtime)
        source.hear(.valueDragged(.changed, at: Point(x: 345, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertTrue(refuses(), "over the right half")
        source.hear(.valueDragged(.changed, at: Point(x: 195, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertFalse(refuses(), "over the left half")
        source.hear(.valueDragged(.changed, at: Point(x: 345, y: 250)), in: runtime)
        runtime.pump.turn()
        source.hear(.valueDragged(.ended, at: Point(x: 345, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertFalse(refuses(), "once it ended")
        XCTAssertEqual(performed, [])
    }

    /// A refusal shown a turn stale, the drag moved over a taken point and ended there with no native drop: where the
    /// host can tell its user let go, the point decides and it performs once; where it cannot, it is cancelled -
    /// nothing performed, the preview cleared.
    func testAnEndWithNoNativeDropFollowsWhatTheHostCanTell() throws {
        for released in [true, nil] as [Bool?] {
            performed = []
            let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
            source.hear(.valueDragged(.began, at: Point(x: 145, y: 250)), in: runtime)
            source.hear(.valueDragged(.changed, at: Point(x: 345, y: 250)), in: runtime)
            runtime.pump.turn()
            source.hear(.valueDragged(.changed, at: Point(x: 195, y: 250)), in: runtime)
            let end = LocalDropAnswer.end(dropped: false, released: released)
            source.hear(.valueDragged(end, at: Point(x: 195, y: 250)), in: runtime)
            runtime.pump.turn()
            XCTAssertEqual(performed, released == true ? [1] : [], "released: \(String(describing: released))")
            XCTAssertNil(preview.wrappedValue)
        }
    }

    /// An end the platform dropped is a release, whatever the host can tell.
    func testANativeDropIsARelease() {
        XCTAssertEqual(LocalDropAnswer.end(dropped: true, released: nil), .ended)
        XCTAssertEqual(LocalDropAnswer.end(dropped: true, released: false), .ended)
        XCTAssertEqual(LocalDropAnswer.end(dropped: false, released: false), .cancelled)
    }

    /// A drag the user cancelled over a point the surface takes performs nothing, and its preview is cleared.
    func testACancelOverATakenPointPerformsNothing() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.valueDragged(.began, at: Point(x: 145, y: 250)), in: runtime)
        source.hear(.valueDragged(.changed, at: Point(x: 195, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(preview.wrappedValue, 1)
        source.hear(.valueDragged(.cancelled, at: Point(x: 195, y: 250)), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(performed, [])
        XCTAssertNil(preview.wrappedValue)
    }
}
