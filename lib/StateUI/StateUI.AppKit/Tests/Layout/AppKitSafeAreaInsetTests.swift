// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit

@MainActor
final class AppKitSafeAreaInsetTests: XCTestCase {
    func testScrollAndItemsRespectTheLocalHeaderAndClearItWhenContentMovesBelow() throws {
        for list in [false, true] {
            let under = State(wrappedValue: true), header = State(wrappedValue: 35.0)
            let host = AppKitRuntime.running(reducesMotion: true) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500) }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .id("content")
                .safeAreaInset(.top) { Text("Measured header").height(header.wrappedValue).id("header") }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            let content = try XCTUnwrap(host.viewForTesting(id: .named("content")))
            let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")))
            let scroll = try XCTUnwrap((native as? NSScrollView) ?? native.subviews.compactMap { $0 as? NSScrollView }.first)
            func contentY() -> CGFloat { content.convert(content.bounds, to: panel).minY }
            XCTAssertEqual(contentY(), 0, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 35, accuracy: 1)
            let insideBar = panel.convert(NSPoint(x: 4, y: 4), to: panel.superview)
            let hit = try XCTUnwrap(panel.hitTest(insideBar))
            XCTAssertFalse(hit === native || hit.isDescendant(of: native), "the local bar takes the press")
            header.wrappedValue = 47
            settle()
            XCTAssertEqual(scroll.contentInsets.top, 47, accuracy: 1)
            under.wrappedValue = false
            settle()
            XCTAssertEqual(contentY(), 47, accuracy: 1)
            XCTAssertEqual(scroll.contentInsets.top, 0)
        }
    }

    /// Content let under its header and back keeps its first row where it stood on every frame: where the content
    /// stands and what it keeps clear of the header change together, at once.
    func testContentLetUnderItsHeaderKeepsItsFirstRowStill() throws {
        for list in [false, true] {
            var now = 0.0
            let under = State(wrappedValue: false)
            let host = AppKitRuntime.running(clock: { now }) {
                Grid {
                    if list { ItemsView(0..<40) { Text("Item \($0)").id("row\($0)") }.id("scroller") }
                    else { ScrollView { Text("First row").height(500).id("row0") }.id("scroller") }
                }
                .ignoresSafeArea(under.wrappedValue ? .top : [])
                .safeAreaInset(.top) { Text("Header").height(35) }
                .width(240).height(160).id("panel")
            }
            defer { host.finish() }
            let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
            panel.frame.size = NSSize(width: 240, height: 160)
            func settle() {
                host.runtime.pump.turn()
                panel.window?.contentView?.layoutSubtreeIfNeeded()
                panel.layoutSubtreeIfNeeded()
                _ = host.runtime.frames.reportLaidOut()
            }
            settle()
            func firstRow() -> NSView? {
                if let row = host.viewForTesting(id: .named("row0")) { return row }
                let native = host.viewForTesting(id: .named("scroller"))
                let scroll = (native as? NSScrollView) ?? native?.subviews.compactMap { $0 as? NSScrollView }.first
                return (scroll?.documentView as? NSCollectionView)?.item(at: IndexPath(item: 0, section: 0))?.view
            }
            let row = try XCTUnwrap(firstRow())
            func rowY() -> CGFloat { row.convert(row.bounds, to: panel).minY }
            XCTAssertEqual(rowY(), 35, accuracy: 1, "below the header")
            for turn in [true, false] {
                under.wrappedValue = turn
                settle()
                var seen: [CGFloat] = [rowY()]
                for _ in 1...8 {
                    now += 40
                    host.advanceAnimationsForTesting()
                    settle()
                    seen.append(rowY())
                }
                XCTAssertTrue(seen.allSatisfy { abs($0 - 35) < 1 }, "the first row stands still: \(seen)")
            }
        }
    }

    func testBottomInsetGrowsWithTheHeadersFontAndAddsToThePagesClearance() throws {
        let font = State(wrappedValue: 14.0)
        let host = AppKitRuntime.running(reducesMotion: true) {
            Grid { ScrollView { Text("Document").height(500) }.id("scroller") }
                .ignoresSafeArea(.bottom)
                .safeAreaInset(.bottom) { Text("Footer").font(.size(font.wrappedValue)) }
                .width(240).height(160).id("panel")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let panel = try XCTUnwrap(host.viewForTesting(id: .named("panel")))
        panel.frame.size = NSSize(width: 240, height: 160)
        func layOut() {
            host.runtime.pump.turn()
            panel.window?.contentView?.layoutSubtreeIfNeeded()
            panel.layoutSubtreeIfNeeded()
            _ = host.runtime.frames.reportLaidOut()
        }
        layOut()
        let native = try XCTUnwrap(host.viewForTesting(id: .named("scroller")) as? AppKitScrollView)
        let before = native.contentInsets.bottom
        XCTAssertGreaterThan(before, 0)
        font.wrappedValue = 30
        layOut()
        let enlarged = native.contentInsets.bottom
        XCTAssertGreaterThan(enlarged, before)
        native.keepClear(Clearance(top: 0, left: 0, bottom: 11, right: 0))
        XCTAssertEqual(native.contentInsets.bottom, enlarged + 11, accuracy: 1)
    }

}
#endif
