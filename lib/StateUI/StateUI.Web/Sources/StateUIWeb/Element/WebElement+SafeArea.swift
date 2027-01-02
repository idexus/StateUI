// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page against what stands over its room - the depths the stylesheet passes down as `--stateui-over-*`.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
extension WebElement {
    /// Shows a page's bar at its foot, and stands the page clear of it.
    func showFootBar() {
        guard type == .page, let view else { return }
        let actions = element.chromeBottomActions
        guard !actions.holdsNothing || footBar != nil else { return }
        let bar = footBar ?? WebFootBar(in: view) { [weak self] in self?.standInTheSafeArea() }
        footBar = bar
        bar.toolbar.holder = element
        bar.show(actions, look: element.bottomBarItemLook, groupSpacing: element.bottomBarGroupSpacing)
        bar.show(element.barEdges[.bottom])
        standInTheSafeArea()
    }

    /// The bar over the page and the one at its foot show the edges the page's rows make.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showBarEdges(_ edges: [RoomSide: BarEdge]) {
        footBar?.show(edges[.bottom])
        onBarEdges?()
    }

    /// Stands the page's content clear of what stands over it - its bar at its foot included - but on an edge where the
    /// content ignores the safe area (`SafeAreaArithmetic.under`); a scroller let under keeps it as its own padding,
    /// its first and last rows clear, and one at its end stays there (`ScrollArithmetic.keptAtEnd`).
    func standInTheSafeArea() {
        guard type == .page, let view else { return }
        let under = SafeAreaArithmetic.under(element.contentIgnoresSafeArea, direction: element.layoutDirection)
        paddedSides = [under.top, under.left, under.bottom, under.right]
        let scroller = element.pageScroller?.web.view
        if scroller !== keyedScroller {
            // The keys that scroll the page find it so.
            // Design: docs/design/platforms/web/input.md#the-keys-that-scroll-the-page
            if let keyedScroller, !keyedScroller.isReleased { keyedScroller.attribute("data-page-scroller", nil) }
            scroller?.attribute("data-page-scroller", "")
            keyedScroller = scroller
        }
        let edges = [("top", under.top), ("left", under.left), ("bottom", under.bottom), ("right", under.right)]
        // The page's padding and what its scroller keeps clear trade in one step: between the two the scroller reaches less
        // far, and one a little short of its end would be read as standing at it.
        WebScrollerPadding.keepingTheEnd(of: scroller) {
            for (edge, runsUnder) in edges { view.style("padding-\(edge)", runsUnder ? nil : depth(edge)) }
            if let depthBoxes { sizeDepthBoxes(depthBoxes) }
            // What stands in the page has nothing over it on an edge the page stands its content clear of.
            let pads = edges.filter { !$0.1 }.map(\.0).joined(separator: " ")
            view.attribute("data-pads", pads.isEmpty ? nil : pads)
            sayRoomSpace()
        }
    }

    /// How deep what stands over the page reaches on `edge`, as CSS writes it: its bar's height over its foot.
    private func depth(_ edge: String) -> String {
        let foot = footBar?.height ?? 0
        return edge == "bottom" && foot > 0
            ? "calc(var(--stateui-over-bottom) + \(WebCSS.pixels(foot) ?? "0px"))" : "var(--stateui-over-\(edge))"
    }

    /// Says the page's layout space as the browser lays it out (`standsContent(in:)`): its whole box, and what of it
    /// stands clear of what is over it - read off the sizes of two boxes as large as the depths the page pads by,
    /// which say it again as any depth turns, a keyboard come up, a bar gone, two depths traded. The page pads itself
    /// again where its content runs under otherwise than it padded by - a bound edge turned included.
    /// Design: docs/design/platforms/web/pages.md#a-chain-at-a-pages-content
    func sayRoomSpace() {
        guard element.type == .page, let view else { return }
        let boxes = depthBoxes ?? {
            let box = { [weak self] (corner: (String, String)) -> WebDOMView in
                let box = WebDOMView(tag: "div")
                box.attribute("class", "stateui-safe-area")
                box.attribute("aria-hidden", "true")
                box.style(corner.0, "0px")
                box.style(corner.1, "0px")
                WebRelay.insert(box.node, into: view.node, at: 0)
                box.followSize { self?.sayRoomSpace() }
                return box
            }
            view.style("position", "relative")
            // As the page's own size turns, a keyboard's or a bar's depth standing as it stood.
            view.followSize { [weak self] in self?.sayRoomSpace() }
            let boxes = (lead: box(("top", "left")), trail: box(("bottom", "right")))
            sizeDepthBoxes(boxes)
            depthBoxes = boxes
            return boxes
        }()
        let read = WebRelay.places([(view.node, view.node), (view.node, boxes.lead.node), (view.node, boxes.trail.node)])
        guard read.count == 3, let page = read[0], let lead = read[1], let trail = read[2] else { return }
        let whole = Rect(x: 0, y: 0, width: page.width, height: page.height)
        let safe = Rect(
            x: lead.width, y: lead.height,
            width: max(0, page.width - lead.width - trail.width), height: max(0, page.height - lead.height - trail.height))
        element.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        followTheSidesItsContentRunsUnder()
        // Its scroller keeps clear in numbers, as on every host, one at its end staying there as they turn.
        element.keepsScrollerClear(measure: Self.measuring)
    }

    /// Pads the page again where its content runs under other sides than it last padded by: an edge a binding turned is
    /// no change of the page's own, nor of any size its observers follow.
    func followTheSidesItsContentRunsUnder() {
        guard type == .page, paddedSides != nil else { return }
        let under = SafeAreaArithmetic.under(element.contentIgnoresSafeArea, direction: element.layoutDirection)
        if [under.top, under.left, under.bottom, under.right] != paddedSides { standInTheSafeArea() }
    }

    /// Sizes `boxes` as the depths the page pads by: the lead as wide as the left's and as tall as the top's, the trail
    /// the right's and the foot's.
    private func sizeDepthBoxes(_ boxes: (lead: WebDOMView, trail: WebDOMView)) {
        boxes.lead.style("width", depth("left"))
        boxes.lead.style("height", depth("top"))
        boxes.trail.style("width", depth("right"))
        boxes.trail.style("height", depth("bottom"))
    }

    /// Where a scroller stands, in CSS pixels.
    static func standing(_ scroller: WebDOMView) -> Point {
        Point(x: WebRelay.number(of: scroller.node, "scrollLeft"), y: WebRelay.number(of: scroller.node, "scrollTop"))
    }

    /// The farthest a scroller stands, in CSS pixels: its content and its padding past its viewport.
    static func reach(_ scroller: WebDOMView) -> Point {
        let number = { (name: String) in WebRelay.number(of: scroller.node, name) }
        return Point(
            x: max(0, number("scrollWidth") - number("clientWidth")), y: max(0, number("scrollHeight") - number("clientHeight")))
    }
}
