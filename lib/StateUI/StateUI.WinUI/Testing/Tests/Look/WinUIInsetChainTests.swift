// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

/// An inset chain on WinUI's ZStack holders: what an inset's layer draws beside what its author wrote.
@MainActor
final class WinUIInsetChainTests: XCTestCase {
    func testPageFootersUseTheInsetMaterialInBothPanes() throws {
        try onUIThread {
            let look = State(wrappedValue: ScrollEdgeLook.automatic)
            let tall = State(wrappedValue: true)
            let host = WinUIRuntime.running(reducesMotion: true, room: WinUITestHost.wideRoom) {
                SidebarView {
                    ScrollView { Text("Menu").height(tall.wrappedValue ? 3000 : 20) }
                        .ignoresSafeArea(.all)
                        .toolbar(.bottom) { Text("Version").hidesWithSidebar(true) }
                        .scrollEdge(look.wrappedValue, at: .bottom)
                } detail: {
                    ScrollView { Text("Detail").height(tall.wrappedValue ? 3000 : 20) }
                        .ignoresSafeArea(.all)
                        .toolbar(.bottom) { Button("Save") {} }
                        .scrollEdge(look.wrappedValue, at: .bottom)
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let pages = host.views(WinUIPageView.self).filter { $0.toolbar != nil }
            XCTAssertEqual(pages.count, 2)
            let driver = WinUIDriver()
            for page in pages {
                let foot = try XCTUnwrap(page.toolbar)
                let acrylic = try XCTUnwrap(page.heldViews().compactMap { $0 as? WinUIAcrylicView }.first)
                for (edge, scrolls, visible) in [
                    (ScrollEdgeLook.automatic, true, true), (.none, true, false), (.hard, true, true),
                    (.hard, false, false), (.automatic, true, true),
                ] {
                    look.wrappedValue = edge
                    tall.wrappedValue = scrolls
                    host.settle { acrylic.isShown == visible && foot.placedFrame.height > 0 }
                    XCTAssertEqual(acrylic.isShown, visible, "\(edge), content scrolls: \(scrolls)")
                    if visible {
                        XCTAssertEqual(acrylic.placedFrame, foot.placedFrame)
                        XCTAssertTrue(try driver.read(acrylic, "background").hasPrefix("acrylic "))
                    }
                }
            }
        }
    }

    func testASidebarFooterUsesTheWindowTintAndReturnsToTheTheme() throws {
        try onUIThread {
            let tinted = State(wrappedValue: false)
            let violet = Color(hex: 0x512BD4, opacity: 0.15)
            let host = WinUIRuntime.running(room: WinUITestHost.wideRoom) {
                SidebarView {
                    ScrollView { Rectangle().fill(.red).height(2400) }
                        .ignoresSafeArea(.all)
                        .safeAreaInset(edge: .bottom) { Text("Footer").height(46).id("foot") }
                } detail: {
                    let on = tinted.wrappedValue
                    WindowSessionPage(key: String(on)) {
                        $0.background = on ? .blur(.thick.tint(violet)) : nil
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let foot = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("foot")))
            let layer = try XCTUnwrap((foot.parent?.native as? WinUIElement)?.view as? WinUIZStackView)
            host.settle { layer.insetGround?.acrylic.isShown == true }
            let ground = try XCTUnwrap(layer.insetGround)
            let driver = WinUIDriver()
            let brush = { try driver.read(ground.acrylic, "background") }
            let theme = try brush()
            XCTAssertFalse(theme.isEmpty)
            tinted.wrappedValue = true
            host.settle { ground.shown?.hue != nil }
            XCTAssertNotNil(ground.shown?.hue)
            let edge = HostMaterial(Material.blur(.regular.tint(violet)).memberValue)
            let ink = try XCTUnwrap(edge.painted?.argb) | 0xFF00_0000
            let actual = try brush()
            XCTAssertTrue(actual.hasPrefix(String(format: "acrylic #%08X ", ink)), actual)
            tinted.wrappedValue = false
            host.settle { ground.shown?.hue == nil }
            XCTAssertEqual(try brush(), theme)
        }
    }

    /// A PAGE'S HUE TINTS THE GROUND BY WHAT IT LETS THROUGH: a window blurred in a color a third there has a foot tinted by a
    /// third of the share an opaque page's has, and no brighter band across its sidebar.
    func testAHueLetThroughTintsTheGroundByAsMuch() {
        XCTAssertEqual(WinUIAcrylicView.share(of: 0xFF_51_2B_D4), Float(InsetGround.tint), accuracy: 0.001)
        XCTAssertEqual(WinUIAcrylicView.share(of: 0x55_51_2B_D4), Float(InsetGround.tint) / 3, accuracy: 0.001)
        XCTAssertEqual(WinUIAcrylicView.share(of: 0), 0)
    }

    /// AN INSET SHOWS ITS GROUND WHILE ROWS PASS UNDER IT: bare at rest, the acrylic its own size under
    /// it and the theme's divider over it once rows are scrolled 10 under, and nothing for no edge or for rows back at
    /// rest.
    func testAnInsetShowsItsGroundWhileRowsPassUnderIt() throws {
        try onUIThread {
            let (offset, look) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: ScrollEdgeLook.hard))
            let host = WinUIRuntime.running(reducesMotion: true) {
                Grid { ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller") }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .scrollEdge(look.wrappedValue, at: .top)
                    .width(240).height(160).id("panel")
            }
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("heading")))
            let layer = try XCTUnwrap((element.parent?.native as? WinUIElement)?.view as? WinUIZStackView)
            let scroll = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            XCTAssertNil(layer.insetGround, "bare at rest")
            for (word, stands, shown) in [
                (ScrollEdgeLook.hard, 10.0, true), (.automatic, 10, true), (.none, 10, false), (.hard, 0, false),
            ] {
                look.wrappedValue = word
                offset.wrappedValue = Point(x: 0, y: stands)
                host.settle { scroll.scroller.standing.offset.y == stands && layer.insetGround?.acrylic.isShown == shown }
                let ground = try XCTUnwrap(layer.insetGround)
                XCTAssertEqual([ground.acrylic.isShown, ground.line.isShown], [shown, shown], "\(word), \(stands) on")
                XCTAssertEqual(ground.acrylic.placedFrame, Rect(x: 0, y: 0, width: 240, height: 35))
                XCTAssertEqual(ground.line.placedFrame, Rect(x: 0, y: 34, width: 240, height: 1), "along its foot")
            }
        }
    }
}
