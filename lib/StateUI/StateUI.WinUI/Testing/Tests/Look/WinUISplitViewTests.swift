// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import CStateUIWinUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUISplitViewTests: XCTestCase {
    func testTheFirstMouseMoveCanLeaveTheDividerAndReverse() throws {
        try onUIThread {
            let host = WinUIRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Left").minimumWidth(25)
                    Text("Right").minimumWidth(25)
                }
                .dividerThickness(8)
                .width(400).height(160)
            }
            let divider = try XCTUnwrap(host.views(WinUISplitDividerView.self).first)
            host.settle { divider.placedFrame.height > 0 }
            let box = divider.placedFrame
            let start = Point(x: box.x + box.width / 2, y: box.y + box.height / 2)
            @MainActor func press(_ phase: StateUIPressPhase, _ dx: Double = 0) -> Bool {
                let point = Point(x: start.x + dx, y: start.y)
                return divider.heardPress(phase, at: point,
                                         inView: Point(x: point.x - divider.placedFrame.x, y: point.y - box.y))
            }
            XCTAssertTrue(press(.down), "claim the pointer before it leaves the hit area")
            for dx in [60.0, -40.0] {
                XCTAssertTrue(press(.moved, dx))
                host.settle { abs(divider.placedFrame.x - box.x - dx) <= 1 }
                XCTAssertEqual(divider.placedFrame.x, box.x + dx, accuracy: 1)
            }
            XCTAssertFalse(press(.letGo))
            XCTAssertTrue(press(.down))
            XCTAssertFalse(press(.takenAway))
            XCTAssertEqual(divider.placedFrame.x, box.x - 40, accuracy: 1)
        }
    }

    func testAnOversizedPaneHasItsOwnViewport() throws {
        try onUIThread {
            let host = WinUIRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(160).splitLength(.fixed(100))
                    Text("Neighbor")
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(WinUISplitView.self).first)
            let viewport = try XCTUnwrap(split.panes.items.first?.view as? WinUISplitPane)
            XCTAssertNotNil(viewport.scroller)
            let label = try XCTUnwrap(host.views(WinUITextView.self).first)
            XCTAssertEqual(viewport.placedFrame.width, 100, accuracy: 1)
            XCTAssertEqual(label.placedFrame.width, 160, accuracy: 1)
            let neighbor = try XCTUnwrap(split.panes.items.compactMap { $0.view as? WinUISplitPane }.last)
            XCTAssertEqual(neighbor.placedFrame.x, 110, accuracy: 1)
        }
    }

    /// A right-to-left pane the user scrolled keeps their position as its slot narrows: its aligned offset moves by
    /// ten points, and so does the scroller, from where the user left it.
    func testAScrolledPaneKeepsTheUsersPositionAsItsSlotNarrows() throws {
        try onUIThread {
            let width = State(wrappedValue: GridLength.fixed(100))
            let host = WinUIRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(260).splitLength(width.projectedValue)
                    Text("Neighbor")
                }
                .dividerThickness(10)
                .layoutDirection(.rightToLeft)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(WinUISplitView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view as? WinUISplitPane)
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
        try onUIThread {
            let host = WinUIRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("First").minimumWidth(25)
                    Text("Second").minimumWidth(25)
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(WinUISplitView.self).first)
            let divider = try XCTUnwrap(host.views(WinUISplitDividerView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view)
            let before = try XCTUnwrap(divider.owner?.splitDividerInfo)
            XCTAssertTrue(before.isAdjustable)
            stateui_winui_value_move(divider.handle, before.value + 12)
            host.settle { abs(pane.placedFrame.width - before.value - 12) < 1 }
            XCTAssertTrue(pane === split.panes.items.first?.view)
            XCTAssertEqual(pane.placedFrame.width, before.value + 12, accuracy: 1)
        }
    }
}
