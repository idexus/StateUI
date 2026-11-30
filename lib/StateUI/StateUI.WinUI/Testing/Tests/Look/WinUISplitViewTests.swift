// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import CStateUIWinUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUISplitViewTests: XCTestCase {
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
