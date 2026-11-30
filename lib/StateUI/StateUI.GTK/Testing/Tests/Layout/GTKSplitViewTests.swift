// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
import CStateUIGTK
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKSplitViewTests: XCTestCase {
    func testAnOversizedPaneHasItsOwnViewport() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(160).splitLength(.fixed(100))
                    Text("Neighbor")
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(GTKSplitView.self).first)
            let viewport = try XCTUnwrap(split.panes.items.first?.view as? GTKScrollView)
            let label = try XCTUnwrap(host.views(GTKTextView.self).first)
            XCTAssertEqual(viewport.placedFrame.width, 100, accuracy: 1)
            XCTAssertEqual(label.placedFrame.width, 160, accuracy: 1)
            let neighbor = try XCTUnwrap(split.panes.items.compactMap { $0.view as? GTKScrollView }.last)
            XCTAssertEqual(neighbor.placedFrame.x, 110, accuracy: 1)
        }
    }

    func testAdjustingTheDividerKeepsTheSameNativePanes() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("First").minimumWidth(25)
                    Text("Second").minimumWidth(25)
                }
                .dividerThickness(10)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(GTKSplitView.self).first)
            let divider = try XCTUnwrap(host.views(GTKSplitDividerView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view)
            let before = try XCTUnwrap(divider.owner?.splitDividerInfo)
            XCTAssertTrue(before.isAdjustable)
            XCTAssertEqual(gtk_accessible_get_accessible_role(divider.widget.opaque), GTK_ACCESSIBLE_ROLE_SEPARATOR)
            let instance = UnsafeMutableRawPointer(divider.widget).assumingMemoryBound(to: GTypeInstance.self)
            let range = try XCTUnwrap(g_type_interface_peek(instance.pointee.g_class, gtk_accessible_range_get_type()))
            let setter = try XCTUnwrap(range.assumingMemoryBound(to: GtkAccessibleRangeInterface.self).pointee.set_current_value)
            XCTAssertNotEqual(setter(divider.widget.opaque, before.value + 12), 0)
            host.settle { abs(pane.placedFrame.width - before.value - 12) < 1 }
            XCTAssertTrue(pane === split.panes.items.first?.view)
            XCTAssertEqual(pane.placedFrame.width, before.value + 12, accuracy: 1)
        }
    }
}
