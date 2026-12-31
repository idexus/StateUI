// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// A layout's own ground and the presses on its empty space.
final class WinUILayoutGroundTests: XCTestCase {
    /// A layout letting presses through stands its ground on a layer under its children: a press there reaches what
    /// stands beneath, the ground still drawn and following its size, its children drawn in their order; taking
    /// presses again, the ground is its own.
    func testAGroundLetThroughStandsOnALayerUnderTheChildren() throws {
        try onUIThread {
            let through = State(wrappedValue: true), wide = State(wrappedValue: 100.0)
            let host = WinUIRuntime.running {
                ZStack {
                    Rectangle().fill(.blue).id("beneath")
                    ZStack {
                        Rectangle().fill(.green).width(20).height(20).alignment(horizontal: .start, vertical: .top)
                        Rectangle().fill(.yellow).width(10).height(10).alignment(horizontal: .start, vertical: .top)
                    }
                    .background(.red).letsInputThrough(through.wrappedValue)
                    .width(wide.wrappedValue).height(100).alignment(horizontal: .start, vertical: .top).id("layout")
                }
                .width(200).height(100).alignment(horizontal: .start, vertical: .top)
            }
            let beneath = try XCTUnwrap(host.view(id: .named("beneath")))
            let layout = try XCTUnwrap(host.view(id: .named("layout")))
            @MainActor func shows(_ x: Double, _ y: Double) -> (red: UInt32, green: UInt32, blue: UInt32) {
                let argb = layout.pixels(at: [(x, y)]).first ?? 0
                return ((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF)
            }
            @MainActor func red(_ x: Double, _ y: Double) -> Bool {
                let c = shows(x, y)
                return c.red > 0xC0 && c.green < 0x40 && c.blue < 0x40
            }
            host.layOut()
            XCTAssertTrue(beneath.reaches(60, 60), "a press on its empty space reaches beneath")
            XCTAssertTrue(red(60, 60), "its ground drawn there")
            let first = shows(5, 5), second = shows(15, 15)
            XCTAssertTrue(first.red > 0xC0 && first.green > 0xC0, "the second child drawn over the first: \(first)")
            XCTAssertTrue(second.green > 0x60 && second.red < 0x40, "the first child over the ground: \(second)")

            wide.wrappedValue = 160
            host.settle { layout.frame.width == 160 }
            host.layOut()
            XCTAssertTrue(red(150, 90), "the ground follows its size")
            XCTAssertTrue(beneath.reaches(150, 90), "and lets a press through there too")

            through.wrappedValue = false
            host.settle { !beneath.reaches(60, 60) }
            XCTAssertFalse(beneath.reaches(60, 60), "taking presses again")
            XCTAssertTrue(layout.reaches(60, 60))
            XCTAssertTrue(red(60, 60), "on its own ground")
        }
    }

    /// A surface painted over a button takes the press there: only a layout that said it lets presses through lets
    /// them past its ground.
    func testAPaintedSurfaceTakesThePressOverWhatStandsBeneath() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                ZStack {
                    Button("Beneath") {}.width(100).height(100).id("beneath")
                    Surface(.gray).id("surface")
                }
                .width(100).height(100)
            }
            let beneath = try XCTUnwrap(host.view(id: .named("beneath")))
            host.layOut()
            XCTAssertFalse(beneath.reaches(50, 50), "the surface takes the press")
        }
    }

    /// A split view letting presses through lets one through a pane whose content overflows it, where the pane's own
    /// scroller stands, as through one whose content fits.
    func testASplitLetsAPressThroughAPaneItsContentOverflows() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                ZStack {
                    Rectangle().fill(.blue).id("beneath")
                    SplitView(.horizontal) {
                        Rectangle().fill(.green).width(30).minimumHeight(300).alignment(horizontal: .start, vertical: .top)
                    }
                    .letsInputThrough(true)
                    .width(100).height(100)
                }
                .width(100).height(100)
            }
            let beneath = try XCTUnwrap(host.view(id: .named("beneath")))
            host.layOut()
            let split = try XCTUnwrap(host.views(WinUISplitView.self).first)
            let content = try XCTUnwrap(host.runtime.tree.root?.first(type: .splitView)?.arrangedChildren.first)
            let pane = split.panes.viewports[content.mount]
            XCTAssertTrue(split.scrolls || pane?.scroller != nil, "a scroller stands for the content")
            XCTAssertTrue(beneath.reaches(70, 50), "beside the content the pane scrolls")
        }
    }

    /// A layout letting presses through is hit on its empty space by none of what it listens for: a tap it hears comes
    /// from its children.
    func testALayoutLettingPressesThroughIsNotHitWhereItListens() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                ZStack {
                    Rectangle().fill(.blue).id("beneath")
                    ZStack { Button("Inside") {}.alignment(horizontal: .start, vertical: .top) }
                        .letsInputThrough(true).onTapped {}.id("layout")
                }
                .width(100).height(100)
            }
            let beneath = try XCTUnwrap(host.view(id: .named("beneath")))
            host.layOut()
            XCTAssertTrue(beneath.reaches(60, 60), "a press on its empty space reaches beneath")
        }
    }
}
