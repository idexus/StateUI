// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A child the browser lays out somewhere new travels there from where it stood, by the host layer's layout motion.
@MainActor
final class WebPlacementsTests: XCTestCase {
    private var now = 0.0
    private let animator = Animator()
    private lazy var travelingLayouts = TravelingLayouts(animator: animator, now: { [unowned self] in now },
        reducesMotion: { false })
    private let placements = WebPlacements()

    /// A stack of two children, standing where the page laid them out, under a motion of 200 ms.
    private func stack() -> (WebLayoutView, WebDOMView, WebDOMView) {
        let layout = WebLayoutView(arrangement: .stack(.vertical))
        let (first, second) = (WebDOMView(tag: "div"), WebDOMView(tag: "div"))
        travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
        layout.placing = placements
        layout.places.travelingLayouts = travelingLayouts
        placements.follow(layout)
        WebPage.layOut(layout.node, at: Rect(x: 0, y: 0, width: 100, height: 100))
        layout.setItems([first, second].map { ($0, { LayoutValues() }) }, travelers: [(1, nil), (2, nil)])
        WebPage.layOut(first.node, at: Rect(x: 0, y: 0, width: 100, height: 40))
        WebPage.layOut(second.node, at: Rect(x: 0, y: 40, width: 100, height: 40))
        placements.settle()
        return (layout, first, second)
    }

    private func frame(at time: Double) {
        now = time
        travelingLayouts.follow(animator.advance(to: time))
        placements.settle()
    }

    /// The second child laid out 60 points lower is drawn where it stood, halfway there at half the time, and at
    /// rest where the page laid it out, drawn over nothing.
    func testAChildLaidOutElsewhereTravelsFromWhereItStood() {
        let (layout, first, second) = stack()
        defer { for view in [layout, first, second] { view.release() } }
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "", "the first arrangement arrives")

        placements.beforeChange(along: [layout])
        layout.places.patchArrived()
        layout.setItems([first, second].map { ($0, { LayoutValues() }) }, travelers: [(1, nil), (2, nil)])
        WebPage.layOut(second.node, at: Rect(x: 0, y: 100, width: 100, height: 40))
        placements.settle()
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "translate(0px, -60px)")
        XCTAssertEqual(WebPage.style(of: first.node, "transform"), "", "a child the page left in place stands")

        frame(at: 100)
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "translate(0px, -30px)")

        frame(at: 200)
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "")
    }

    /// A CHANGE READS THE PLACES OF ITS OWN LAYOUTS ALONE: those from the changing view up; a stack elsewhere on
    /// the page is not read, however many children it holds.
    func testAChangeReadsThePlacesOfItsOwnLayoutsAlone() {
        let (layout, first, second) = stack()
        let (other, third, fourth) = stack()
        defer { for view in [layout, first, second, other, third, fourth] { view.release() } }

        WebPage.layOut(first.node, at: Rect(x: 0, y: 3, width: 100, height: 40))
        WebPage.layOut(third.node, at: Rect(x: 0, y: 7, width: 100, height: 40))
        placements.beforeChange(along: [layout])

        XCTAssertEqual(first.slot?.y, 3, "its own layout's child, read")
        XCTAssertEqual(third.slot?.y, 0, "the other stack's, as it was")
    }

    /// A stack losing a row shrinks in the stack above it on the way, and what stands under it travels up: the
    /// layouts above a change are placed again with it, as on every host - a change below resizes their children.
    func testAStackLosingARowShrinksInTheStackAboveItOnTheWay() {
        let outer = WebLayoutView(arrangement: .stack(.vertical))
        let inner = WebLayoutView(arrangement: .stack(.vertical))
        let (below, first, second) = (WebDOMView(tag: "div"), WebDOMView(tag: "div"), WebDOMView(tag: "div"))
        defer { for view in [outer, inner, below, first, second] { view.release() } }
        travelingLayouts.applicationLaw = .eased(.milliseconds(200), curve: .linear)
        for layout in [outer, inner] {
            layout.placing = placements
            layout.places.travelingLayouts = travelingLayouts
            placements.follow(layout)
        }
        WebPage.layOut(outer.node, at: Rect(x: 0, y: 0, width: 100, height: 200))
        outer.setItems([inner, below].map { ($0, { LayoutValues() }) }, travelers: [(1, nil), (2, nil)])
        inner.setItems([first, second].map { ($0, { LayoutValues() }) }, travelers: [(3, nil), (4, nil)])
        WebPage.layOut(inner.node, at: Rect(x: 0, y: 0, width: 100, height: 80))
        WebPage.layOut(below.node, at: Rect(x: 0, y: 80, width: 100, height: 40))
        WebPage.layOut(first.node, at: Rect(x: 0, y: 0, width: 100, height: 40))
        WebPage.layOut(second.node, at: Rect(x: 0, y: 40, width: 100, height: 40))
        placements.settle()

        placements.beforeChange(along: [inner, outer])
        inner.places.patchArrived()
        inner.setItems([first].map { ($0, { LayoutValues() }) }, travelers: [(3, nil)])
        WebPage.layOut(inner.node, at: Rect(x: 0, y: 0, width: 100, height: 40))
        WebPage.layOut(below.node, at: Rect(x: 0, y: 40, width: 100, height: 40))
        placements.settle()
        frame(at: 100)

        XCTAssertEqual(WebPage.style(of: inner.node, "height"), "60px", "the stack halfway shrunk")
        XCTAssertEqual(WebPage.style(of: below.node, "transform"), "translate(0px, 20px)", "what stands under it halfway up")

        frame(at: 200)
        XCTAssertEqual(WebPage.style(of: inner.node, "height"), "")
        XCTAssertEqual(WebPage.style(of: below.node, "transform"), "")
    }

    /// A child laid out wider is drawn at the widths it passes through, its end margin keeping its slot's room; at
    /// rest its own CSS stands again.
    func testAChildLaidOutWiderGrowsInsideItsSlot() {
        let (layout, first, second) = stack()
        defer { for view in [layout, first, second] { view.release() } }

        placements.beforeChange(along: [layout])
        layout.places.patchArrived()
        layout.setItems([first, second].map { ($0, { LayoutValues() }) }, travelers: [(1, nil), (2, nil)])
        WebPage.layOut(first.node, at: Rect(x: 0, y: 0, width: 200, height: 40))
        placements.settle()
        frame(at: 100)

        XCTAssertEqual(WebPage.style(of: first.node, "width"), "150px")
        XCTAssertEqual(WebPage.style(of: first.node, "margin-inline-end"), "calc(0px + 50px)")

        frame(at: 200)
        XCTAssertEqual(WebPage.style(of: first.node, "width"), "")
        XCTAssertEqual(WebPage.style(of: first.node, "margin-inline-end"), "")
    }

    /// A PANEL TAKES A VIEW HALFWAY THROUGH ITS TRAVEL and nothing of the travel is left on it.
    func testAPaneTakesAViewHalfwayThroughItsFormerTravel() {
        let (layout, first, second) = stack()
        defer { for view in [layout, first, second] { view.release() } }

        placements.beforeChange(along: [layout])
        layout.places.patchArrived()
        layout.setItems(
            [first, second].map { ($0, { LayoutValues() }) },
            travelers: [(1, nil), (2, nil)])
        WebPage.layOut(second.node,
                       at: Rect(x: 0, y: 100, width: 200, height: 40))
        placements.settle()
        frame(at: 100)

        XCTAssertNotNil(second.traveling)
        XCTAssertFalse(second.overridden.isEmpty)

        let pane = WebSplitPane(child: second, onScroll: {})
        defer { pane.release() }
        let box = Rect(x: 0, y: 0, width: 80, height: 40)
        pane.place(slot: box, childFrame: box, isShut: false)

        XCTAssertNil(second.traveling, "the old layout still places the editor")
        XCTAssertTrue(second.overridden.isEmpty)
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "")
        XCTAssertEqual(WebPage.style(of: second.node, "width"), "80px")
    }

    /// A LAYOUT THAT MOVES NOTHING ENDS THE TRAVEL a view was on in the one before.
    func testAScrollerEndsTheFormerLayoutsTravel() {
        let (layout, first, second) = stack()
        let scroll = WebScrollView()
        scroll.places.travelingLayouts = travelingLayouts
        defer {
            for view in [layout, scroll, first, second] { view.release() }
        }

        placements.beforeChange(along: [layout])
        layout.places.patchArrived()
        layout.setItems(
            [first, second].map { ($0, { LayoutValues() }) },
            travelers: [(1, nil), (2, nil)])
        WebPage.layOut(second.node,
                       at: Rect(x: 0, y: 100, width: 200, height: 40))
        placements.settle()
        frame(at: 100)

        XCTAssertNotNil(travelingLayouts.travel(of: 2))
        XCTAssertFalse(second.overridden.isEmpty)

        layout.setItems([(first, { LayoutValues() })],
                        travelers: [(1, nil)])
        scroll.setItems([(second, { LayoutValues() })],
                        travelers: [(2, nil)])

        XCTAssertNil(travelingLayouts.travel(of: 2),
                     "the former layout still moves the document")
        frame(at: 300)

        XCTAssertTrue(second.overridden.isEmpty)
        XCTAssertEqual(WebPage.style(of: second.node, "transform"), "")
        XCTAssertEqual(WebPage.style(of: second.node, "width"), "")
        XCTAssertEqual(WebPage.style(of: second.node, "margin-inline-end"), "")
    }
}
