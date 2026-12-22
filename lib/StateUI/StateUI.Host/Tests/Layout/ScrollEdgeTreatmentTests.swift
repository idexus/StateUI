// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What each edge of a scroller's room shows, as the views from it up to its room say it: the nearest naming a side.
@MainActor
final class ScrollEdgeTreatmentTests: XCTestCase {
    /// The scroller of the views `tree` describes, mounted as a window's page.
    private func scroller(_ tree: @escaping () -> Node) throws -> MountedElement {
        let bench = LayoutBench()
        benches.append(bench)
        bench.mounted(tree)
        return try XCTUnwrap(bench.element(.scrollView))
    }

    private var benches: [LayoutBench] = []

    /// THE NEAREST WORD WINS ON EACH SIDE: a scroller saying `.hard` at its top under a stack saying `.none` at both
    /// ends shows a hard top and no bottom; nothing said, `.automatic`.
    func testTheNearestWordWinsOnEachSide() throws {
        let said = try scroller {
            VStack { ScrollView { Text("Rows") }.scrollEdge(.hard, at: .top) }.scrollEdge(.none).node
        }
        XCTAssertEqual(said.scrollEdgeTreatment(at: .top), .hard, "the scroller's own")
        XCTAssertEqual(said.scrollEdgeTreatment(at: .bottom), .none, "the stack's")
        XCTAssertEqual(said.scrollEdgeTreatment(at: .left), .automatic, "nobody's")
        XCTAssertEqual(try scroller { ScrollView { Text("Rows") }.node }.scrollEdgeTreatment(at: .top), .automatic)
    }

    /// AN AUTOMATIC WORD STOPS THE WAY UP: a scroller saying `.automatic` at its foot under a stack saying `.none`
    /// shows the platform's own there.
    func testAnAutomaticWordStopsTheWayUp() throws {
        let said = try scroller {
            VStack { ScrollView { Text("Rows") }.scrollEdge(.automatic, at: .bottom) }.scrollEdge(.none).node
        }
        XCTAssertEqual(said.scrollEdgeTreatment(at: .bottom), .automatic)
        XCTAssertEqual(said.scrollEdgeTreatment(at: .top), .none)
    }

    /// THE LAST WORD OF ONE VIEW WINS: a view saying `.none` and then `.hard` at its top shows a hard top.
    func testTheLastWordOfOneViewWins() throws {
        let said = try scroller {
            ScrollView { Text("Rows") }.scrollEdge(.none, at: .top).scrollEdge(.hard, at: .top).node
        }
        XCTAssertEqual(said.scrollEdgeTreatment(at: .top), .hard)
    }

    /// A START IS THE SIDE ITS VIEW STARTS AT: a stack laid out right to left saying `.hard` at its start shows a hard
    /// right, its scroller laid out left to right below it.
    func testAStartIsTheSideItsViewStartsAt() throws {
        let said = try scroller {
            VStack { ScrollView { Text("Rows") }.layoutDirection(.leftToRight) }
                .scrollEdge(.hard, at: .start).layoutDirection(.rightToLeft).node
        }
        XCTAssertEqual(said.scrollEdgeTreatment(at: .right), .hard)
        XCTAssertEqual(said.scrollEdgeTreatment(at: .left), .automatic)
    }
}
