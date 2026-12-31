// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

final class GTKScrollSupersededTests: XCTestCase {
    func testAnOlderSettleCannotFinishTheNewScrollDuringItsGlide() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: false) {
                ItemsView(0..<40) { Text("Row \($0)").height(44) }.width(300).height(300)
            }
            defer { host.finish() }
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            @MainActor func rowHeights() -> [Int32] {
                guard let widget = list.list else { return [] }
                var heights: [Int32] = []
                var row = gtk_widget_get_first_child(widget)
                while let each = row {
                    if gtk_widget_get_mapped(each) != 0 { heights.append(gtk_widget_get_height(each)) }
                    row = gtk_widget_get_next_sibling(each)
                }
                return heights
            }
            let ids = list.holders.entries.sections.flatMap(\.items)
            guard ids.count == 40 else { return XCTFail("Missing rows") }
            host.settle { rowHeights().count > 4 && list.holders.holder(of: ids[3])?.shown != nil }
            XCTAssertNotNil(list.holders.holder(of: ids[3])?.shown)
            let row = Double(try XCTUnwrap(rowHeights().first))
            list.scroll(to: ids[0], alignment: .nearest, answering: nil)
            list.scroll(to: ids[3], alignment: .start, answering: nil)
            XCTAssertTrue(list.glidesForTesting)
            host.settle { list.holders.scrollTarget == nil }
            XCTAssertNil(list.holders.scrollTarget)
            XCTAssertFalse(list.glidesForTesting, "The call was answered while its animation could still move the row")
            host.settle { !list.glidesForTesting }
            XCTAssertEqual(list.offsetForTesting, 3 * row, accuracy: 1)
        }
    }
}
