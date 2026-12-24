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
            let (offset, treatment) = (State(wrappedValue: Point(x: 0, y: 0)), State(wrappedValue: ScrollEdgeTreatment.hard))
            let host = WinUIRuntime.running(reducesMotion: true) {
                Grid { ScrollView { Rectangle().fill(.red).height(900) }.scrollOffset(offset.projectedValue).id("scroller") }
                    .ignoresSafeArea(.top)
                    .safeAreaInset(edge: .top) { Text("Heading").height(35).id("heading") }
                    .scrollEdge(treatment.wrappedValue, at: .top)
                    .width(240).height(160).id("panel")
            }
            let element = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("heading")))
            let layer = try XCTUnwrap((element.parent?.native as? WinUIElement)?.view as? WinUIZStackView)
            let scroll = try XCTUnwrap(host.views(WinUIScrollView.self).first)
            XCTAssertNil(layer.insetGround, "bare at rest")
            for (word, stands, shown) in [
                (ScrollEdgeTreatment.hard, 10.0, true), (.automatic, 10, true), (.none, 10, false), (.hard, 0, false),
            ] {
                treatment.wrappedValue = word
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
