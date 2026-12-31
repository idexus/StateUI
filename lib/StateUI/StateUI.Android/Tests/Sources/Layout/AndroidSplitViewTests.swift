// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidSplitViewTests: XCTestCase {
    static var allTests: [(String, (AndroidSplitViewTests) -> () throws -> Void)] {
        [
            ("testAnOversizedPaneHasItsOwnViewport", testAnOversizedPaneHasItsOwnViewport),
            ("testAdjustingTheDividerKeepsTheSameNativePanes", testAdjustingTheDividerKeepsTheSameNativePanes),
            ("testAScrolledPaneKeepsTheUsersPositionAsItsSlotNarrows", testAScrolledPaneKeepsTheUsersPositionAsItsSlotNarrows),
        ]
    }

    func testAnOversizedPaneHasItsOwnViewport() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(160).splitLength(.fixed(100))
                    Text("Neighbor")
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSplitView.self).first)
            let viewport = try XCTUnwrap(split.panes.items.first?.view as? AndroidSplitPane)
            XCTAssertNotNil(viewport.scroller)
            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            XCTAssertEqual(viewport.placedFrame.width, 100, accuracy: 1)
            XCTAssertEqual(label.placedFrame.width, 160, accuracy: 1)
            let neighbor = try XCTUnwrap(split.panes.items.compactMap { $0.view as? AndroidSplitPane }.last)
            XCTAssertEqual(neighbor.placedFrame.x, 110, accuracy: 1)
        }
    }

    /// A right-to-left pane the user scrolled keeps their position as its slot narrows: its aligned offset moves by
    /// ten points, and so does the scroller, from where the user left it.
    func testAScrolledPaneKeepsTheUsersPositionAsItsSlotNarrows() throws {
        try onMainActor {
            let width = State(wrappedValue: GridLength.fixed(100))
            let host = AndroidRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(260).splitLength(width.projectedValue)
                    Text("Neighbor")
                }
                .dividerThickness(10)
                .layoutDirection(.rightToLeft)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSplitView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view as? AndroidSplitPane)
            let scroller = try XCTUnwrap(pane.scroller)
            host.settle { abs(pane.standingOffset.x - 160) < 1 }
            XCTAssertEqual(pane.standingOffset.x, 160, accuracy: 1, "aligned to its reading start")
            scroller.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic, horizontalBar: .automatic,
                           offset: Point(x: 40, y: 0))
            host.settle { abs(pane.standingOffset.x - 40) < 1 }
            width.wrappedValue = .fixed(90)
            host.settle {
                host.layOut()
                return abs(pane.placedFrame.width - 90) < 1
            }
            host.settle { abs(pane.standingOffset.x - 50) < 1 }
            XCTAssertEqual(pane.standingOffset.x, 50, accuracy: 1, "the user's position, moved by ten")
        }
    }

    func testAdjustingTheDividerKeepsTheSameNativePanes() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("First").minimumWidth(25)
                    Text("Second").minimumWidth(25)
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSplitView.self).first)
            let divider = try XCTUnwrap(host.views(AndroidSplitDividerView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view)
            let before = try XCTUnwrap(divider.owner?.splitDividerInfo)
            XCTAssertTrue(before.isAdjustable)
            XCTAssertTrue(TestAccessibility.setProgress(before.value + 12, on: divider))
            host.settle {
                host.layOut()
                return abs(pane.placedFrame.width - before.value - 12) < 1
            }
            XCTAssertTrue(pane === split.panes.items.first?.view)
            XCTAssertEqual(pane.placedFrame.width, before.value + 12, accuracy: 1)
        }
    }
}
