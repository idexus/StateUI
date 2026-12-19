// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

final class GTKPressedRowTests: XCTestCase {
    func testReleaseCannotOpenTheRecordThatReplacedThePressedOne() throws {
        try onUIThread {
            let rows = State(wrappedValue: [1, 2, 3])
            var opened: [Int] = []
            let host = GTKRuntime.running(reducesMotion: true) {
                ItemsView(rows.wrappedValue, id: \.self) { Text("Row \($0)").height(48) }
                    .width(300).height(200).onItemActivated { opened.append($0) }
            }
            defer { host.finish() }
            let view = try XCTUnwrap(host.views(GTKItemsView.self).first)
            @MainActor func rowHeights() -> [Int32] {
                guard let widget = view.list else { return [] }
                var heights: [Int32] = []
                var row = gtk_widget_get_first_child(widget)
                while let each = row {
                    if gtk_widget_get_mapped(each) != 0 { heights.append(gtk_widget_get_height(each)) }
                    row = gtk_widget_get_next_sibling(each)
                }
                return heights
            }
            host.settle { rowHeights().count == 3 }
            let list = try XCTUnwrap(view.list)
            let input = try XCTUnwrap(view.listInput)
            let cell = try XCTUnwrap(view.made.values.first { $0.place == 0 })
            var middle = graphene_point_t(
                x: Float(gtk_widget_get_width(cell.widget)) / 2, y: Float(gtk_widget_get_height(cell.widget)) / 2)
            var point = graphene_point_t()
            XCTAssertNotEqual(gtk_widget_compute_point(cell.widget, list, &middle, &point), 0)
            let args = [1.0, Double(point.x), Double(point.y)]
            let first = view.identity(at: 0)
            GTKTestHost.emit(input.pressSeen, "pressed", args)
            GTKTestHost.emit(input.click, "pressed", args)
            rows.wrappedValue = [4, 2, 3]
            host.settle { view.identity(at: 0) != first && rowHeights().count == 3 }
            host.layOut()
            XCTAssertNotEqual(view.identity(at: 0), first)
            GTKTestHost.emit(input.click, "released", args)
            host.step()
            XCTAssertEqual(opened, [], "The press belonged to row 1")
            GTKTestHost.emit(input.pressSeen, "pressed", args)
            GTKTestHost.emit(input.click, "pressed", args)
            GTKTestHost.emit(input.click, "released", args)
            host.settle { !opened.isEmpty }
            XCTAssertEqual(opened, [4])
        }
    }
}
