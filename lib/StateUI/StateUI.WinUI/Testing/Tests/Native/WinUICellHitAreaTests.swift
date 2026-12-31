// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUICellHitAreaTests: XCTestCase {
    func testAReleasedCellLeavesNoHitAreaInTheRelay() throws {
        try onUIThread {
            let shown = State(wrappedValue: true)
            let host = WinUIRuntime.running(reducesMotion: true) {
                VStack {
                    if shown.wrappedValue {
                        ItemsView(0..<4) { Text("Item \($0)") }.width(300).height(200)
                    }
                    Text("Below")
                }
            }
            @MainActor func cellNumber() throws -> Int64 {
                let list = try XCTUnwrap(host.views(WinUIItemsView.self).first)
                return list.makeCell(item: true).number
            }
            // A panel with no listeners or flyout reveals the relay's hit-area decision for a number.
            let probe = WinUIItemCell()
            @MainActor func background(_ key: Int64) -> String? {
                WinUIMenu().relayed {
                    stateui_winui_set_context_menu(probe.handle, key, $0, $1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
                }
                return WinUIStrings.read { stateui_winui_read(probe.handle, "takesEmptySpace", $0, $1) }
            }
            XCTAssertEqual(background(probe.number), "0")
            let number = try cellNumber()
            defer { stateui_winui_take_empty_space(probe.handle, number, .unsaid) }
            XCTAssertEqual(background(number), "1", "A live item cell takes its whole room")

            shown.wrappedValue = false
            // The view's number goes as its last holder lets go; its deinit, which tells the relay, may run after.
            host.settle { WinUIView.find(number) == nil && background(number) == "0" }
            XCTAssertNil(WinUIView.find(number))
            XCTAssertEqual(background(number), "0", "A dead cell number must have no hit-area reservation")
        }
    }
}
