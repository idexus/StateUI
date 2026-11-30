// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitSplitTests: XCTestCase {
    func testAShrinkingOverflowKeepsTheRightToLeftReadingEdge() throws {
        let minimum = State(wrappedValue: 160.0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            VStack {
                SplitView(.horizontal) {
                    Rectangle().width(minimum.wrappedValue).minimumWidth(minimum.wrappedValue).horizontalAlignment(.start)
                        .splitLength(.fixed(100)).id("page")
                    Rectangle()
                }.layoutDirection(.rightToLeft).width(240).height(80).id("split")
            }
        }
        defer { host.finish() }
        let layout = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        layout.frame = NSRect(x: 0, y: 0, width: 240, height: 80)
        layout.layoutSubtreeIfNeeded()
        let pane = try XCTUnwrap(host.viewForTesting(id: .named("page"))?.enclosingScrollView)
        XCTAssertEqual(pane.contentView.bounds.minX, 60, accuracy: 0.01)
        minimum.wrappedValue = 120
        host.runtime.pump.turn()
        layout.layoutSubtreeIfNeeded()
        let width = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("page"))?.number(VisualElementContract.minimumWidth.token))
        XCTAssertEqual(width, 120, accuracy: 0.01)
        XCTAssertEqual(pane.documentView?.frame.width ?? 0, 120, accuracy: 0.01)
        XCTAssertEqual(pane.contentView.bounds.minX, 20, accuracy: 0.01)
    }

    func testDisablingTheSplitDuringADragRestoresItsCommittedLayout() throws {
        let enabled = State(wrappedValue: true)
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                Rectangle().id("first")
                Rectangle()
            }
            .width(206).height(60).isEnabled(enabled.wrappedValue).id("split")
        }
        defer { host.finish() }
        let owner = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("split")))
        let layout = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        layout.frame = NSRect(x: 0, y: 0, width: 206, height: 60)
        layout.layoutSubtreeIfNeeded()
        let divider = try XCTUnwrap(owner.first(type: SplitDividerContract.nodeType))
        let field = try XCTUnwrap(host.viewForTesting(id: .named("first")))
        XCTAssertTrue(divider.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(divider.hear(.drag(.changed, x: 20, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 120, accuracy: 0.01)
        enabled.wrappedValue = false
        host.runtime.pump.turn()
        XCTAssertFalse(divider.hear(.drag(.ended, x: 20, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 100, accuracy: 0.01)
        XCTAssertFalse(owner.splitPresentation?.isResizing == true)
    }

    func testTheHandleResizesOnlyItsNeighborsAndAChangedAxisKeepsTheNativeField() throws {
        let axis = State(wrappedValue: Orientation.horizontal)
        let host = AppKitRuntime.running {
            SplitView(axis.wrappedValue) {
                TextField("Working copy").id("field")
                Surface(.teal).id("middle")
                Surface(.orange).id("end")
            }
            .dividerThickness(8)
            .width(916).height(200).id("split")
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        let field = try XCTUnwrap(host.viewForTesting(id: .named("field")))
        let middle = try XCTUnwrap(host.viewForTesting(id: .named("middle")))
        let last = try XCTUnwrap(host.viewForTesting(id: .named("end")))
        split.frame = NSRect(x: 0, y: 0, width: 916, height: 200)
        split.layoutSubtreeIfNeeded()
        let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("split")))
        let divider = try XCTUnwrap(element.first(type: SplitDividerContract.nodeType))
        let handle = try XCTUnwrap(divider.native as? AppKitElement)
        XCTAssertTrue(handle.view is AppKitSplitDivider)
        XCTAssertEqual(field.frame.width, 300, accuracy: 0.01)
        XCTAssertEqual(last.frame.width, 300, accuracy: 0.01)
        XCTAssertTrue(divider.hear(.drag(.began, x: 0, y: 0, from: .zero), in: host.runtime))
        XCTAssertTrue(divider.hear(.drag(.changed, x: 40, y: 0, from: .zero), in: host.runtime))
        XCTAssertEqual(field.frame.width, 340, accuracy: 0.01)
        XCTAssertEqual(middle.frame.width, 260, accuracy: 0.01)
        XCTAssertEqual(last.frame.width, 300, accuracy: 0.01)
        XCTAssertTrue(divider.hear(.drag(.ended, x: 40, y: 0, from: .zero), in: host.runtime))
        axis.wrappedValue = .vertical
        host.runtime.pump.turn()
        split.layoutSubtreeIfNeeded()
        XCTAssertIdentical(host.viewForTesting(id: .named("field")), field)
        axis.wrappedValue = .horizontal
        host.runtime.pump.turn()
        split.layoutSubtreeIfNeeded()
        XCTAssertEqual(field.frame.width, 340, accuracy: 0.01)
    }

    func testAChildLargerThanItsFixedSlotCanScrollWithinIt() throws {
        let host = AppKitRuntime.running {
            SplitView(.horizontal) {
                Text("Wide").minimumWidth(140).splitLength(.fixed(100)).id("wide")
                Text("Neighbor").id("next")
            }
            .dividerThickness(8).width(500).height(100).id("split")
        }
        defer { host.finish() }
        let split = try XCTUnwrap(host.viewForTesting(id: .named("split")) as? AppKitSplitView)
        split.frame = NSRect(x: 0, y: 0, width: 500, height: 100)
        split.layoutSubtreeIfNeeded()
        let wide = try XCTUnwrap(host.viewForTesting(id: .named("wide")))
        let pane = try XCTUnwrap(wide.enclosingScrollView)
        XCTAssertEqual(pane.frame.width, 100, accuracy: 0.01)
        XCTAssertEqual(wide.frame.width, 140, accuracy: 0.01)
        XCTAssertTrue(pane.hasHorizontalScroller)
        let neighbor = try XCTUnwrap(host.viewForTesting(id: .named("next"))?.enclosingScrollView)
        XCTAssertEqual(neighbor.frame.minX, 108, accuracy: 0.01)
    }
}
#endif
