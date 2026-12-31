// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A layout stands its children's elements on the page in the tree's order.
@MainActor
final class WebLayoutViewTests: XCTestCase {
    private final class CountingGrid: WebLayoutView {
        var placed = 0
        var tracks = 0

        override func place(_ view: WebDOMView, _ values: LayoutValues) {
            placed += 1
            super.place(view, values)
        }

        override func style(_ name: String, _ value: String?) {
            if name == "grid-template-columns" { tracks += 1 }
            super.style(name, value)
        }
    }

    func testAResizeUpdatesOnlyTheGridWhoseChoiceChanges() {
        let grid = CountingGrid(arrangement: .grid)
        let field = WebTextView()
        defer { grid.release(); field.release() }
        func resize(_ width: Double) {
            WebPage.layOut(grid.node, at: Rect(x: 0, y: 0, width: width, height: 50))
            grid.setPadding(Insets(10))
        }
        resize(340)
        grid.setTracks(rows: Thresholds([]), columns: Thresholds([.fill]).from(400, [.fill]).from(480, [.fill, .fill]))
        grid.setItems([(field, { LayoutValues() })])
        grid.placed = 0
        grid.tracks = 0
        for width in 341...499 { resize(Double(width)) }
        XCTAssertEqual(grid.placed, 0)
        XCTAssertEqual(grid.tracks, 0)
        resize(500)
        resize(590)
        XCTAssertEqual(grid.tracks, 1)
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-columns"), "minmax(0, 1fr) minmax(0, 1fr)")
        resize(499)
        XCTAssertEqual(grid.tracks, 2)
        XCTAssertEqual(grid.placed, 0, "a change of tracks does not restyle a fixed cell")
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-columns"), "minmax(0, 1fr)")
        resize(470)
        XCTAssertEqual(grid.tracks, 2)
        grid.setTracks(rows: Thresholds([]), columns: Thresholds([.fill]).from(460, [.fill, .fill]))
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-columns"), "minmax(0, 1fr)")
        resize(480)
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-columns"), "minmax(0, 1fr) minmax(0, 1fr)")
        grid.setTracks(rows: Thresholds([]), columns: Thresholds([]))
        XCTAssertEqual(grid.sizeFollowerCount, 0)
    }

    func testTurningAStackMovesBothGapsAndKeepsItsChildren() {
        let layout = WebLayoutView(arrangement: .stack(.horizontal))
        let child = WebTextView()
        defer { layout.release(); child.release() }
        layout.setItems([(child, { LayoutValues() })])

        layout.setStack(orientation: .horizontal, spacing: 8, lines: .wrapped())
        XCTAssertEqual(WebPage.style(of: layout.node, "row-gap"), "8px")
        XCTAssertEqual(WebPage.style(of: layout.node, "column-gap"), "8px")

        layout.setStack(orientation: .vertical, spacing: 8, lines: .wrapped(spacing: 16))
        XCTAssertEqual(WebPage.style(of: layout.node, "flex-direction"), "column")
        XCTAssertEqual(WebPage.style(of: layout.node, "row-gap"), "8px")
        XCTAssertEqual(WebPage.style(of: layout.node, "column-gap"), "16px")
        XCTAssertEqual(WebPage.children(of: layout.node), [child.node])
    }

    /// Reordered, the children stand in their new order: each takes its place in turn, whatever stood there before.
    func testAReorderedLayoutStandsItsChildrenInTheirNewOrder() {
        let layout = WebLayoutView(arrangement: .stack(.vertical))
        let (a, b, c) = (WebTextView(), WebTextView(), WebTextView())
        defer { for view in [layout, a, b, c] { view.release() } }

        layout.setItems([a, b, c].map { ($0, { LayoutValues() }) })
        XCTAssertEqual(WebPage.children(of: layout.node), [a.node, b.node, c.node])

        layout.setItems([c, b, a].map { ($0, { LayoutValues() }) })
        XCTAssertEqual(WebPage.children(of: layout.node), [c.node, b.node, a.node])

        layout.setItems([b, a].map { ($0, { LayoutValues() }) })
        XCTAssertEqual(WebPage.children(of: layout.node), [b.node, a.node], "a child no longer held leaves")
    }

    /// A grid's cells and tracks are the host layer's (`GridArithmetic`): a cell no grid has stands in the nearest
    /// there is - past the most tracks in the last, before the first in the first - and a track of no number is one
    /// share.
    func testAGridsCellsAndTracksAreTheHostLayers() {
        let grid = WebLayoutView(arrangement: .grid)
        let (far, before) = (WebTextView(), WebTextView())
        defer { for view in [grid, far, before] { view.release() } }
        var farCell = LayoutValues()
        (farCell.row, farCell.rowSpan) = (Int.max, Int.max)
        var beforeCell = LayoutValues()
        beforeCell.column = -3

        grid.setTracks(rows: Thresholds([]), columns: Thresholds([.proportional(.infinity), .fixed(.nan)]))
        grid.setItems([(far, { farCell }), (before, { beforeCell })])

        XCTAssertEqual(WebPage.style(of: far.node, "grid-row"), "1000 / span 1")
        XCTAssertEqual(WebPage.style(of: before.node, "grid-column"), "1 / span 1")
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-columns"), "minmax(0, 1fr) minmax(0, 1fr)")
        XCTAssertEqual(WebPage.style(of: grid.node, "grid-template-rows").components(separatedBy: "minmax(").count - 1, 1000)
    }

    /// A ROW SHORT OF ROOM TAKES IT FROM ITS WORDS: the browser shrinks a label by its natural width, as the host
    /// layer's rule does on every other host, down to nothing; a button keeps its own width, and a column shrinks
    /// none.
    func testARowShortOfRoomTakesItFromItsWords() {
        let row = WebLayoutView(arrangement: .stack(.horizontal))
        let column = WebLayoutView(arrangement: .stack(.vertical))
        let (title, button, line) = (WebTextView(), WebTextView(), WebTextView())
        defer { for view in [row, column, title, button, line] { view.release() } }
        var words = LayoutValues()
        words.words = .bare
        var boxed = LayoutValues()
        boxed.words = .boxed

        row.setItems([(title, { words }), (button, { boxed })])
        column.setItems([(line, { words })])

        XCTAssertEqual(WebPage.style(of: title.node, "flex"), "0 1 auto")
        XCTAssertEqual(WebPage.style(of: title.node, "min-width"), "0")
        XCTAssertEqual(WebPage.style(of: button.node, "flex"), "none")
        XCTAssertEqual(WebPage.style(of: line.node, "flex"), "none")
    }

    /// A margin below nothing shifts the child as a margin does on every host - the clock's marks stand left of
    /// and above the center by such margins; a padding is never below nothing.
    func testAMarginBelowNothingShiftsTheChild() {
        let layout = WebLayoutView(arrangement: .grid)
        let mark = WebTextView()
        defer { for view in [layout, mark] { view.release() } }
        var values = LayoutValues()
        values.margin = Insets(start: -188, top: -94, end: 0, bottom: 0)
        layout.setItems([(mark, { values })])

        XCTAssertEqual(WebPage.style(of: mark.node, "margin-inline-start"), "-188px", "left of where it would stand")
        XCTAssertEqual(WebPage.style(of: mark.node, "margin-block-start"), "-94px", "and above it")
    }

    /// A ZStack's child keeps its own opacity as the stack places its children again: a row's press light, hidden,
    /// stays hidden as the row's look changes under the pointer.
    func testAStackedChildKeepsItsOwnOpacityAsItIsPlacedAgain() {
        let layout = WebLayoutView(arrangement: .layers)
        let light = WebLayoutView(arrangement: .single)
        defer { for view in [layout, light] { view.release() } }
        layout.setItems([(light, { LayoutValues() })])
        light.setOpacity(0)

        layout.setItems([(light, { LayoutValues() })])
        XCTAssertEqual(WebPage.style(of: light.node, "opacity"), "0", "its own opacity, placed again")
    }

    /// A DOCUMENT THAT OUTLIVES ITS SCROLLER IS FOLLOWED BY IT NO MORE: a view moved from scroller to scroller is followed by
    /// the one it stands in alone, however many went.
    func testAScrollerLeavingStopsFollowingItsMovedDocument() {
        let child = WebDOMView(tag: "div")
        let next = WebLayoutView(arrangement: .single)
        defer {
            next.release()
            child.release()
        }
        let before = child.sizeFollowerCount
        for _ in 0..<8 {
            let scroller = WebScrollView()
            scroller.setItems([(child, { LayoutValues() })])
            XCTAssertEqual(child.sizeFollowerCount, before + 1)
            next.setItems([(child, { LayoutValues() })])
            scroller.release()
            XCTAssertEqual(child.sizeFollowerCount, before, "a former scroller follows the document still")
            next.setItems([])
        }
    }
}
