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
    /// A pane its child fits cuts nothing: what the child draws moved past the pane - and past the split, which does not
    /// clip - stands there, under a pointer too.
    func testAPaneItsChildFitsShowsWhatItDrawsPastItsEdge() throws {
        try onUIThread {
            let host = GTKRuntime.running(reducesMotion: true) {
                ZStack {
                    SplitView(.horizontal) {
                        Rectangle().fill(.red).width(20).height(20)
                            .horizontalAlignment(.start).verticalAlignment(.start)
                            .translationX(30).translationY(30)
                    }
                    .width(40).height(40).horizontalAlignment(.start).verticalAlignment(.start)
                }
                .width(100).height(100).horizontalAlignment(.start).verticalAlignment(.start).id("room")
            }
            for _ in 0..<3 {
                host.runtime.pump.turn()
                host.layOut()
            }
            let room = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("room"))?.native as? GTKElement)?.view?.widget)
            let window = UnsafeMutableRawPointer(try XCTUnwrap(gtk_widget_get_root(room))).assumingMemoryBound(to: GtkWidget.self)
            let split = try XCTUnwrap(host.views(GTKSplitView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view as? GTKScrollView)
            let shape = try XCTUnwrap(host.views(GTKShapeView.self).first)
            XCTAssertEqual(pane.placedFrame.width, 20, accuracy: 1, "the pane stands as large as its child")
            var corner = graphene_rect_t()
            XCTAssertNotEqual(gtk_widget_compute_bounds(room, window, &corner), 0)
            // Inside the split past the pane, then past the split too.
            for point in [(35.0, 35.0), (45.0, 45.0)] {
                let picked = gtk_widget_pick(window, Double(corner.origin.x) + point.0, Double(corner.origin.y) + point.1, GTK_PICK_DEFAULT)
                XCTAssertTrue(picked == shape.widget, "the rectangle moved past its pane stands at \(point)")
            }
        }
    }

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
            XCTAssertEqual(gtk_widget_get_overflow(viewport.scroller.widget), GTK_OVERFLOW_HIDDEN, "a pane that scrolls cuts")
            let neighbor = try XCTUnwrap(split.panes.items.compactMap { $0.view as? GTKScrollView }.last)
            XCTAssertEqual(neighbor.placedFrame.x, 110, accuracy: 1)
        }
    }

    /// A right-to-left pane the user scrolled keeps their position as its slot narrows: its aligned offset moves by
    /// ten points, and so does the scroller, from where the user left it.
    func testAScrolledPaneKeepsTheUsersPositionAsItsSlotNarrows() throws {
        try onUIThread {
            let width = State(wrappedValue: GridLength.fixed(100))
            let host = GTKRuntime.running(reducesMotion: true) {
                SplitView(.horizontal) {
                    Text("Wide").minimumWidth(260).splitLength(width.projectedValue)
                    Text("Neighbor")
                }
                .dividerThickness(10)
                .layoutDirection(.rightToLeft)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(GTKSplitView.self).first)
            let pane = try XCTUnwrap(split.panes.items.first?.view as? GTKScrollView)
            host.settle { abs(pane.standing.offset.x - 160) < 1 }
            XCTAssertEqual(pane.standing.offset.x, 160, accuracy: 1, "aligned to its reading start")
            pane.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic, horizontalBar: .automatic,
                       offset: Point(x: 40, y: 0))
            host.settle { abs(pane.standing.offset.x - 40) < 1 }
            width.wrappedValue = .fixed(90)
            host.settle {
                host.layOut()
                return abs(pane.placedFrame.width - 90) < 1
            }
            host.settle { abs(pane.standing.offset.x - 50) < 1 }
            XCTAssertEqual(pane.standing.offset.x, 50, accuracy: 1, "the user's position, moved by ten")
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
