// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A ZStack whose children a placing run stands draws each as the run says, about the middle of the place it gives.
@MainActor
final class WebPlacingRunTests: XCTestCase {
    private func run(width: Double, height: Double, shade: Double = 0) -> HostPlacements {
        HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 0, y: 0, width: width, height: height), translationX: 0, translationY: 0, rotation: 90,
                scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: shade),
        ], direction: .leftToRight)
    }

    /// The same turn at a new size is drawn about the new size's middle: the matrix's pivot is the place's, so a run
    /// that first placed a card in a room not yet measured leaves it where the next one puts it.
    func testTheSameTurnAtANewSizeTurnsAboutItsNewMiddle() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { for view in [layout, card] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])

        layout.setPlacement(run(width: 10, height: 10))
        let small = WebPage.style(of: card.node, "transform")
        layout.setPlacement(run(width: 100, height: 200))
        let large = WebPage.style(of: card.node, "transform")

        // A quarter turn about (50, 100) moves the corner by (150, 50): x = 50 + 100, y = 100 - 50.
        XCTAssertNotEqual(small, large, "the matrix is written again for the new size")
        let matrix = large.range(of: "matrix3d(").map { large[$0.upperBound...] } ?? ""
        let numbers = matrix.dropLast().split(separator: ",").compactMap { Double($0.trimmingPrefix(" ")) }
        XCTAssertEqual(numbers.count, 16)
        XCTAssertEqual(numbers.count == 16 ? numbers[12] : 0, 150, accuracy: 1e-9, "turned about the middle of 100 x 200")
        XCTAssertEqual(numbers.count == 16 ? numbers[13] : 0, 50, accuracy: 1e-9, "turned about the middle of 100 x 200")
    }

    /// A CHILD THE RUN PLACES NEVER READS ITS OWN VALUES: what it states of its place is read for a child past the
    /// run's end alone, and once.
    func testAChildTheRunPlacesNeverReadsItsOwnValues() {
        let layout = WebLayoutView(arrangement: .layers)
        let (placed, beyond) = (WebLayoutView(arrangement: .single), WebLayoutView(arrangement: .single))
        defer { for view in [layout, placed, beyond] { view.release() } }
        var reads = [0, 0]
        layout.setPlacement(run(width: 40, height: 40))

        layout.setItems([
            (placed, { reads[0] += 1; return LayoutValues() }),
            (beyond, { reads[1] += 1; return LayoutValues() }),
        ])
        layout.setPlacement(run(width: 60, height: 60))

        XCTAssertEqual(reads, [0, 1], "the placed child read nothing; the one past the run, once")
    }

    /// EACH CHILD IS DRAWN AT ITS PLACE IN THE RUN'S ORDER: its z-index is where it stands back to front, as the
    /// run ranks it; a child the run places none of after them.
    func testEachChildIsDrawnAtItsPlaceInTheRunsOrder() {
        let layout = WebLayoutView(arrangement: .layers)
        let children = (0..<4).map { _ in WebLayoutView(arrangement: .single) }
        defer { for view in [layout] + children { view.release() } }
        layout.setItems(children.map { child in (child, { LayoutValues() }) })

        layout.setPlacement(HostPlacements(places: [2, 0, 1].map { rank in
            HostPlacement(
                bounds: Rect(x: 0, y: 0, width: 10, height: 10), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 1, zIndex: rank, shade: 0)
        }, direction: .leftToRight))

        XCTAssertEqual(children.map { WebPage.style(of: $0.node, "z-index") }, ["2", "0", "1", "3"])
    }

    /// A CHILD'S OWN OPACITY TURNING UNDER A RUN IS DRAWN UNDER THE RUN'S: a run drawing its card half transparent over
    /// the card's own 0.8 draws 0.4, and the card's own turned to 0.4, the run standing, 0.2.
    func testAChildsOwnOpacityTurningUnderARunIsDrawnUnderTheRuns() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { for view in [layout, card] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])
        card.setOpacity(0.8)
        layout.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 0, y: 0, width: 100, height: 100), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 0.5, zIndex: 0, shade: 0),
        ], direction: .leftToRight))
        let drawn = { Double(WebPage.style(of: card.node, "opacity")) ?? -1 }
        XCTAssertEqual(drawn(), 0.4, accuracy: 0.001, "the run's over the card's own")
        card.setOpacity(0.4)
        XCTAssertEqual(drawn(), 0.2, accuracy: 0.001, "the card's own turned under the run standing")
    }

    /// A CHILD LEAVING A RUN STANDS AS ITS AUTHOR WROTE IT: moved from a run drawing it half transparent into a
    /// column, the card is drawn at its own 0.4 and stands in the column's flow, the run's corner let go.
    func testAChildLeavingARunStandsAsItsAuthorWroteIt() {
        let (layout, column) = (WebLayoutView(arrangement: .layers), WebLayoutView(arrangement: .stack(.vertical)))
        let (card, after) = (WebLayoutView(arrangement: .single), WebLayoutView(arrangement: .single))
        defer { for view in [layout, column, card, after] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])
        card.setOpacity(0.4)
        layout.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 30, y: 40, width: 100, height: 100), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 0.5, zIndex: 0, shade: 0),
        ], direction: .leftToRight))
        let drawn = { Double(WebPage.style(of: card.node, "opacity")) ?? -1 }
        XCTAssertEqual(drawn(), 0.2, accuracy: 0.001, "under the run")

        layout.setItems([])
        column.setItems([(card, { LayoutValues() }), (after, { LayoutValues() })])
        XCTAssertNil(card.placedByRun, "the run let go")
        XCTAssertEqual(drawn(), 0.4, accuracy: 0.001, "its own opacity alone")
        XCTAssertNotEqual(WebPage.style(of: card.node, "position"), "absolute", "in the column's flow")
        XCTAssertEqual(WebPage.style(of: card.node, "top"), "", "no run's corner")
    }

    /// A CHILD TAKEN FROM A RUN INTO A CHAIN STANDS AS ITS AUTHOR WROTE IT: moved straight into a holder standing its
    /// children by a chain's places, the card is drawn at its own 0.4 at its box, the run's move and opacity let go.
    func testAChildTakenFromARunIntoAChainStandsAsItsAuthorWroteIt() {
        let (run, chain) = (WebLayoutView(arrangement: .layers), WebLayoutView(arrangement: .layers))
        let (card, other) = (WebLayoutView(arrangement: .single), WebLayoutView(arrangement: .single))
        defer { for view in [run, chain, card, other] { view.release() } }
        run.setItems([(card, { LayoutValues() })])
        card.setOpacity(0.4)
        run.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 30, y: 40, width: 100, height: 100), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 0.5, zIndex: 0, shade: 0),
        ], direction: .leftToRight))
        chain.setItems([(other, { LayoutValues() })])
        chain.standByChain([Rect(x: 0, y: 0, width: 300, height: 20), Rect(x: 0, y: 20, width: 300, height: 160)])

        run.setItems([])
        chain.setItems([(other, { LayoutValues() }), (card, { LayoutValues() })])
        XCTAssertNil(card.placedByRun, "the run let go")
        XCTAssertEqual(Double(WebPage.style(of: card.node, "opacity")) ?? -1, 0.4, accuracy: 0.001, "its own opacity alone")
        XCTAssertEqual(WebPage.style(of: card.node, "transform"), "", "the run's move gone")
        XCTAssertEqual(WebPage.style(of: card.node, "top"), "20px", "at the chain's box")
    }

    /// A LAYERED LAYOUT LEAVING A RUN KEEPS ITS OWN POSITIONING: back in a column's flow, it stands relative again, the
    /// box its own children are placed in.
    func testALayeredLayoutLeavingARunKeepsItsOwnPositioning() {
        let (run, column) = (WebLayoutView(arrangement: .layers), WebLayoutView(arrangement: .stack(.vertical)))
        let card = WebLayoutView(arrangement: .layers)
        defer { for view in [run, column, card] { view.release() } }
        run.setItems([(card, { LayoutValues() })])
        run.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 0, y: 0, width: 100, height: 100), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: 0),
        ], direction: .leftToRight))
        XCTAssertEqual(WebPage.style(of: card.node, "position"), "absolute")
        run.setItems([])
        column.setItems([(card, { LayoutValues() })])
        XCTAssertEqual(WebPage.style(of: card.node, "position"), "relative", "its own positioning back")
    }

    /// A RUN'S PLACE IS A MOVE, drawn over the layout's corner on a layer of the card's own: what moves every frame
    /// is composed by the browser, with no layout of the page.
    func testARunsPlaceIsAMoveOnALayerOfItsOwn() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { for view in [layout, card] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])

        layout.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 30, y: 40, width: 100, height: 140), translationX: 0, translationY: 0, rotation: 0,
                scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: 0),
        ], direction: .leftToRight))

        XCTAssertEqual(WebPage.style(of: card.node, "left"), "0px")
        XCTAssertEqual(WebPage.style(of: card.node, "top"), "0px")
        XCTAssertEqual(WebPage.style(of: card.node, "transform"), "translate(30px, 40px)")
        XCTAssertEqual(WebPage.style(of: card.node, "will-change"), "transform")
    }

    /// A RUN STANDING RIGHT TO LEFT STANDS ITS CARD FROM THE RIGHT CORNER and moves it left as far as the run wrote
    /// it right - the mirror of its place, with no read of the room - its move along and its turn the other way.
    func testARunRightToLeftStandsItsCardFromTheRightCorner() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { for view in [layout, card] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])
        func run(_ direction: LayoutDirection) -> HostPlacements {
            HostPlacements(places: [
                HostPlacement(
                    bounds: Rect(x: 30, y: 40, width: 100, height: 140), translationX: 0, translationY: 0, rotation: 0,
                    scaleX: 1, scaleY: 1, opacity: 1, zIndex: 0, shade: 0),
            ], direction: direction)
        }

        layout.setPlacement(run(.rightToLeft))
        XCTAssertEqual(WebPage.style(of: card.node, "right"), "0px")
        XCTAssertEqual(WebPage.style(of: card.node, "left"), "")
        XCTAssertEqual(WebPage.style(of: card.node, "transform"), "translate(-30px, 40px)")

        layout.setPlacement(run(.leftToRight))
        XCTAssertEqual(WebPage.style(of: card.node, "left"), "0px")
        XCTAssertEqual(WebPage.style(of: card.node, "right"), "", "the corner turned back")
        XCTAssertEqual(WebPage.style(of: card.node, "transform"), "translate(30px, 40px)")
    }

    /// A card the run places wears the run's shade on its second layer - the dark over a far card - and none on its
    /// face: the shade drawn whole would stand as a black card behind the face.
    func testACardsSecondLayerWearsTheRunsShade() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .grid)
        let (face, shade) = (WebLayoutView(arrangement: .single), WebLayoutView(arrangement: .single))
        defer { for view in [layout, card, face, shade] { view.release() } }
        card.setItems([(face, { LayoutValues() }), (shade, { LayoutValues() })])
        layout.setItems([(card, { LayoutValues() })])

        layout.setPlacement(run(width: 100, height: 140, shade: 0.4))
        XCTAssertEqual(WebPage.style(of: shade.node, "opacity"), "0.4", "the far card's shade")
        XCTAssertEqual(WebPage.style(of: face.node, "opacity"), "", "and its face whole")

        layout.setPlacement(run(width: 100, height: 140, shade: 0))
        XCTAssertEqual(WebPage.style(of: shade.node, "opacity"), "0", "the front card wears none")
    }

    /// A card the run places stands at the size the run gives it, in a room lower than the card: its slot bounds it
    /// no more, so a shorter room makes the card smaller by the run's scale and never squashes it.
    func testACardTheRunPlacesIsNotBoundByItsRoom() {
        let layout = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { for view in [layout, card] { view.release() } }
        layout.setItems([(card, { LayoutValues() })])
        XCTAssertEqual(WebPage.style(of: card.node, "max-height"), "100%", "an unplaced child stays in its room")

        layout.setPlacement(run(width: 176, height: 248))
        XCTAssertEqual(WebPage.style(of: card.node, "max-height"), "none", "the run's height, whatever the room's")
        XCTAssertEqual(WebPage.style(of: card.node, "max-width"), "none", "and its width")
    }

    /// A PANEL TAKES A CARD FROM A RUN with its own drawing alone.
    func testAPaneTakesOnlyTheCardsOwnDrawing() {
        let run = WebLayoutView(arrangement: .layers)
        let card = WebLayoutView(arrangement: .single)
        defer { run.release(); card.release() }

        card.innerScale = 1.25
        let own = WebPage.style(of: card.node, "transform")
        run.setItems([(card, { LayoutValues() })])
        run.setPlacement(HostPlacements(places: [
            HostPlacement(
                bounds: Rect(x: 30, y: 40, width: 100, height: 100),
                translationX: 0, translationY: 0, rotation: 90,
                scaleX: 1, scaleY: 1, opacity: 0.5,
                zIndex: 0, shade: 0)
        ], direction: .rightToLeft))

        XCTAssertNotEqual(WebPage.style(of: card.node, "transform"), own)
        run.setItems([])

        let pane = WebSplitPane(child: card, onScroll: {})
        defer { pane.release() }
        let box = Rect(x: 0, y: 0, width: 100, height: 100)
        pane.place(slot: box, childFrame: box, isShut: false)

        XCTAssertNil(card.placedDrawing)
        XCTAssertNil(card.placedAt)
        XCTAssertNil(card.placedSize)
        XCTAssertFalse(card.placedFromRight)
        XCTAssertEqual(WebPage.style(of: card.node, "will-change"), "")
        XCTAssertEqual(WebPage.style(of: card.node, "transform"), own,
                       "the pane kept the run's drawing")
    }

    /// A PANEL TURNS ITS VIEW ABOUT THE MIDDLE IT HAS NOW.
    func testAPaneTurnsItsChildAboutItsNewMiddle() {
        let card = WebLayoutView(arrangement: .single)
        let pane = WebSplitPane(child: card, onScroll: {})
        defer { pane.release(); card.release() }

        card.setTransform(HostDrawingTransform(rotation: 90))

        for (width, height) in [(100.0, 80.0), (160.0, 100.0)] {
            let box = Rect(x: 0, y: 0, width: width, height: height)
            pane.place(slot: box, childFrame: box, isShut: false)

            let text = WebPage.style(of: card.node, "transform")
            let matrix = text.range(of: "matrix3d(")
                .map { text[$0.upperBound...] } ?? ""
            let numbers = matrix.dropLast().split(separator: ",")
                .compactMap { Double($0.trimmingPrefix(" ")) }

            XCTAssertEqual(numbers.count, 16)
            guard numbers.count == 16 else { return }
            XCTAssertEqual(numbers[12], (width + height) / 2,
                           accuracy: 1e-9, "the pane kept the old pivot")
            XCTAssertEqual(numbers[13], (height - width) / 2,
                           accuracy: 1e-9, "the pane kept the old pivot")
        }
    }
}
