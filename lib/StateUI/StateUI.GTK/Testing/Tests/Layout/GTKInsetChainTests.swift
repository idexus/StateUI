// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

/// An inset chain on GTK's ZStack holders: what an inset's layer draws beside what its author wrote.
@MainActor
final class GTKInsetChainTests: XCTestCase {
    /// AN INSET SHOWS ITS GROUND WHILE ROWS PASS UNDER IT: the rows show through at rest and with no
    /// edge; scrolled 10 under it, the header bar's ground hides them, its shadow - its border for a hard edge - past
    /// its foot.
    func testAnInsetShowsItsGroundWhileRowsPassUnderIt() throws {
        try onUIThread {
            let (offset, treatment) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: ScrollEdgeTreatment.hard))
            let host = GTKRuntime.running(reducesMotion: true) {
                Grid { ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller") }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top, spacing: 0) { Text("").height(35).id("heading") }
                    .scrollEdge(treatment.wrappedValue, at: .top)
                    .width(240).height(160).id("panel")
            }
            let panel = try XCTUnwrap(host.view(id: .named("panel")))
            let scroll = try XCTUnwrap(host.views(GTKScrollView.self).first)
            let red: UInt32 = 0xFFFF_0000
            XCTAssertEqual(panel.pixels(at: [(120, 17), (120, 35.5)]), [0, red], "the rows clear of it at rest")
            var past: [UInt32] = []
            for (word, stands) in [(ScrollEdgeTreatment.hard, 40.0), (.automatic, 40), (.none, 40), (.hard, 0)] {
                treatment.wrappedValue = word
                offset.wrappedValue = Point(x: 0, y: stands)
                host.settle { scroll.scroller.standing.offset.y == stands }
                host.frame()
                let drawn = panel.pixels(at: [(120, 17), (120, 35.5)])
                switch (word, stands) {
                case (.none, _): XCTAssertEqual(drawn, [red, red], "the rows as they are")
                case (_, 0): XCTAssertEqual(drawn, [0, red], "bare again")
                default:
                    XCTAssertEqual(drawn[0] >> 24, 0xFF, "\(word): a ground")
                    XCTAssertNotEqual(drawn[0], red, "\(word): over the rows")
                    XCTAssertNotEqual(drawn[1], red, "\(word): an edge past its foot")
                    past.append(drawn[1])
                }
            }
            XCTAssertNotEqual(past.first, past.last, "a border for the hard edge, a shadow for GNOME's own")
        }
    }
}
