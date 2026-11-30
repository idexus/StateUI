// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

final class WinUIScrollViewTests: XCTestCase {
    /// A scroller shows its content through its viewport: what is scrolled away is cut off at its edges, where any
    /// other StateUI layout draws past them.
    func testAScrollerCutsItsContentOffAtItsEdges() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    ScrollView {
                        Rectangle()
                            .fill(.red)
                            .height(2000)
                    }.height(100)
                }
                .height(300)
                .verticalAlignment(.start)
            }
            let stack = try XCTUnwrap(host.views(WinUIStackView.self).first)

            XCTAssertEqual(stack.pixels(at: [(5, 50), (5, 150)]), [0xFFFF_0000, 0], "red inside, nothing below")
        }
    }

    /// A scroller outlines itself on its shape and cuts what it shows to that shape.
    func testAScrollerOutlinesItselfAndCutsWhatItShowsToItsShape() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                ScrollView {
                    Rectangle()
                        .fill(.red)
                        .height(400)
                }
                .padding(10)
                .shape(.roundedRectangle(20))
                .stroke(Color(hex: 0x0000FF))
                .lineWidth(2)
                .width(100)
                .height(80)
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            let scroll = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            XCTAssertEqual(
                scroll.pixels(at: [(50, 0.5), (50, 40), (0.5, 0.5)]), [0xFF00_00FF, 0xFFFF_0000, 0],
                "the outline at the top edge, the content inside, the corner cut")
        }
    }

    /// A scroller the program sends to its end as its room shrinks stands at its end: the end it was sent to is
    /// where it stands as the room changes, though WinUI moves it only after.
    func testAScrollerSentToItsEndAsItsRoomShrinksStandsAtItsEnd() throws {
        try onUIThread {
            let (offset, room) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: 300.0))
            let host = WinUIRuntime.running(reducesMotion: true) {
                VStack {
                    ScrollView {
                        Rectangle()
                            .fill(.red)
                            .height(3000)
                    }
                    .scrollOffset(offset.projectedValue)
                    .height(room.wrappedValue)
                }
                .verticalAlignment(.start)
            }
            let scroll = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            offset.wrappedValue = Point(x: 0, y: 100)
            host.settle { scroll.scroller.standing.offset.y == 100 }

            offset.wrappedValue = Point(x: 0, y: 10_000)
            room.wrappedValue = 240
            let atItsEnd = { () -> Bool in
                let (offset, reach) = scroll.scroller.standing
                return reach.y == 2760 && abs(offset.y - reach.y) < 0.5
            }
            host.settle(until: atItsEnd)
            XCTAssertTrue(atItsEnd(), "at \(scroll.scroller.standing.offset.y) of \(scroll.scroller.standing.reach.y)")
        }
    }

    /// A scroller at its end the program sends elsewhere as its room shrinks stands where it was sent: it left its
    /// end, though WinUI moves it only after.
    func testAScrollerSentFromItsEndAsItsRoomShrinksStandsWhereItWasSent() throws {
        try onUIThread {
            let (offset, room) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: 300.0))
            let host = WinUIRuntime.running(reducesMotion: true) {
                VStack {
                    ScrollView {
                        Rectangle()
                            .fill(.red)
                            .height(3000)
                    }
                    .scrollOffset(offset.projectedValue)
                    .height(room.wrappedValue)
                }
                .verticalAlignment(.start)
            }
            let scroll = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            offset.wrappedValue = Point(x: 0, y: 10_000)
            host.settle { scroll.scroller.standing.offset.y == 2700 }

            offset.wrappedValue = Point(x: 0, y: 100)
            room.wrappedValue = 240
            host.settle { scroll.scroller.standing.reach.y == 2760 && scroll.scroller.standing.offset.y == 100 }
            for _ in 0..<20 { host.step() }
            XCTAssertEqual(scroll.scroller.standing.offset.y, 100, "where it was sent, its reach \(scroll.scroller.standing.reach.y)")
        }
    }
}
