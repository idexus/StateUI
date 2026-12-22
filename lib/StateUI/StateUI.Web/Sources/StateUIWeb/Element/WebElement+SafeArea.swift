// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page against what stands over its room - the depths the stylesheet passes down as `--stateui-over-*`.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
extension WebElement {
    /// Shows a page's bottom view - the one declared innermost on its path - and its bar at its foot over its foot, and
    /// stands the page clear of them.
    func showBottomView() {
        guard type == .page, let view else { return }
        let shown = element.chromeBottomView?.web.placedElement
        let actions = element.chromeBottomActions
        guard shown != nil || !actions.isEmpty || bottomView != nil else { return }
        let bar = bottomView ?? WebBottomView(in: view) { [weak self] in self?.standInTheSafeArea() }
        bottomView = bar
        bar.show(shown, toolbar: actions, buttons: element.barButtonStyle, groupSpacing: element.barGroupSpacing)
        standInTheSafeArea()
    }

    /// Stands the page's content clear of what stands over it - its bottom view included - but on an edge where the
    /// content ignores the safe area (`SafeAreaArithmetic.under`); a scroller let under keeps it as its own padding,
    /// its first and last rows clear, and one at its end stays there (`ScrollArithmetic.keptAtEnd`).
    func standInTheSafeArea() {
        guard type == .page, let view else { return }
        let under = SafeAreaArithmetic.under(element.contentIgnoresSafeArea, direction: element.layoutDirection)
        let scroller = element.pageScroller?.web.view
        let (standing, before) = (scroller.map(Self.standing) ?? .zero, scroller.map(Self.reach) ?? .zero)
        let edges = [("top", under.top), ("left", under.left), ("bottom", under.bottom), ("right", under.right)]
        for (edge, runsUnder) in edges { view.style("padding-\(edge)", runsUnder ? nil : depth(edge)) }
        for (edge, _) in edges { safeAreaBox?.style(edge, depth(edge)) }
        // The scroller pads itself, its author's padding beside the depths; an item scrolled into view stands clear too
        // - of none where a chain at the content keeps its whole clearance.
        let runs = element.chainKeepsClearance ? (top: false, left: false, bottom: false, right: false) : under
        (scroller as? any WebPageScroller)?.runUnder(WebPageDepths(
            top: runs.top ? depth("top") : nil, left: runs.left ? depth("left") : nil,
            bottom: runs.bottom ? depth("bottom") : nil, right: runs.right ? depth("right") : nil))
        if let scroller, let end = ScrollArithmetic.keptAtEnd(standing, reach: before, now: Self.reach(scroller)) {
            WebRelay.setNumber(scroller.node, "scrollLeft", end.x)
            WebRelay.setNumber(scroller.node, "scrollTop", end.y)
        }
        bottomView?.follow(runsUnder: under.bottom, scroller: scroller, edge: element.chromeBottomViewEdge)
        // What stands in the page has nothing over it on an edge the page stands its content clear of.
        let pads = edges.filter { !$0.1 }.map(\.0).joined(separator: " ")
        view.attribute("data-pads", pads.isEmpty ? nil : pads)
    }

    /// How deep what stands over the page reaches on `edge`, as CSS writes it: its bottom view's height over its foot.
    private func depth(_ edge: String) -> String {
        let foot = bottomView?.height ?? 0
        return edge == "bottom" && foot > 0
            ? "calc(var(--stateui-over-bottom) + \(WebCSS.pixels(foot) ?? "0px"))" : "var(--stateui-over-\(edge))"
    }

    /// Says the page's layout space as the browser lays it out (`standsContent(in:)`): its whole box, and what of it
    /// stands clear of what is over it - read off a box standing at the depths the page pads by, which says it again
    /// as they turn, a keyboard come up or a bar gone. The page pads itself again where its content runs under now.
    /// Design: docs/design/platforms/web/pages.md#a-chain-at-a-pages-content
    func sayRoomSpace() {
        guard element.type == .page, let view else { return }
        let box = safeAreaBox ?? {
            let box = WebDOMView(tag: "div")
            box.attribute("class", "stateui-safe-area")
            box.attribute("aria-hidden", "true")
            view.style("position", "relative")
            WebRelay.insert(box.node, into: view.node, at: 0)
            for edge in ["top", "left", "bottom", "right"] { box.style(edge, depth(edge)) }
            box.followSize { [weak self] in self?.sayRoomSpace() }
            safeAreaBox = box
            return box
        }()
        let read = WebRelay.places([(view.node, view.node), (view.node, box.node)])
        guard read.count == 2, let whole = read[0], let safe = read[1] else { return }
        let under = { SafeAreaArithmetic.under(self.element.contentIgnoresSafeArea, direction: self.element.layoutDirection) }
        let (before, keeping) = (under(), element.chainKeepsClearance)
        element.standsContent(in: LayoutSpace(whole: whole, safe: safe, ground: whole))
        if under() != before || element.chainKeepsClearance != keeping { standInTheSafeArea() }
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
