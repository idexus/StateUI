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

    /// Moved from a refused point to one taken and let go there before a turn showed it taken: the release performs
    /// once, what the point proposes.
    func testALiftOverATakenPointBeforeATurnShowedItPerformsOnce() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.changed, x: 200, y: 0, from: .zero), in: runtime)
        runtime.pump.turn()
        XCTAssertNil(preview.wrappedValue, "the right half refuses")
        source.hear(.drag(.changed, x: 50, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.ended, x: 50, y: 0, from: .zero), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(performed, [1])
        XCTAssertNil(preview.wrappedValue)
    }

    /// A drag the user cancelled over a point the surface takes performs nothing, and its preview is cleared.
    func testACancelOverATakenPointPerformsNothing() throws {
        let source = try XCTUnwrap(runtime.tree.root?.first(id: .named("source")))
        source.hear(.drag(.began, x: 0, y: 0, from: .zero), in: runtime)
        source.hear(.drag(.changed, x: 50, y: 0, from: .zero), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(preview.wrappedValue, 1)
        source.hear(.drag(.cancelled, x: 50, y: 0, from: .zero), in: runtime)
        runtime.pump.turn()
        XCTAssertEqual(performed, [])
        XCTAssertNil(preview.wrappedValue)
    }
}
