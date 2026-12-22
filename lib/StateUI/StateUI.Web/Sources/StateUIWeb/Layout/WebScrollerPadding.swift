// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The depth of what stands over a page, in CSS, on each edge its scroller runs under; nil on an edge it stands clear of.
struct WebPageDepths: Equatable {
    var top: String?
    var left: String?
    var bottom: String?
    var right: String?

    /// The depth on the logical side `side` - CSS's `inline-start`, `block-start`, `inline-end` or `block-end` - the
    /// start and the end `direction`'s.
    func depth(on side: String, _ direction: LayoutDirection) -> String? {
        let (start, end) = direction == .rightToLeft ? (right, left) : (left, right)
        switch side {
        case "inline-start": return start
        case "block-start": return top
        case "inline-end": return end
        default: return bottom
        }
    }
}

/// What stands around a scroller's document, written by one owner so no part overwrites another: the author's padding,
/// what it keeps clear of a view over it (`keepClear`), and the depth of its page's bars where it runs under them.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
struct WebScrollerPadding: Equatable {
    var authored: Insets?
    var clearance = Clearance.none
    var depths = WebPageDepths()
    /// Whether the page's depths stand here: none while a chain at its content keeps the whole clearance in numbers.
    var showsDepths = true

    /// Pads `view`, a list, by all of it, and scrolls an item into view clear of what stands over it.
    @MainActor
    func write(on view: WebDOMView) {
        let direction: LayoutDirection = view.isRightToLeft ? .rightToLeft : .leftToRight
        let whole = clearance == .none ? authored
            : SafeAreaArithmetic.padding(authored ?? Insets(0), keeping: clearance, direction: direction)
        for (side, length) in WebCSS.sides(whole) {
            view.style("padding-\(side)", Self.sum(length, depth(side, direction)))
        }
        for (side, length) in kept(direction) { view.style("scroll-padding-\(side)", length) }
    }

    /// Pads `view`, a scroller's grid, by the author's padding, and stands its document - `rows` and `columns` - between
    /// tracks as deep as what it keeps clear, which no size of its own counts.
    /// Design: docs/design/platforms/web/layout.md#a-scrollers-own-size
    @MainActor
    func writeTracks(on view: WebDOMView, rows: String, columns: String) {
        let kept = Dictionary(uniqueKeysWithValues: kept(view.isRightToLeft ? .rightToLeft : .leftToRight))
        for (side, length) in WebCSS.sides(authored) { view.style("padding-\(side)", length) }
        for (side, length) in kept { view.style("scroll-padding-\(side)", length) }
        let track = { (side: String) in kept[side]?.map { "calc(\($0) + 0%)" } ?? "0px" }
        view.style("grid-template-rows", "\(track("block-start")) \(rows) \(track("block-end"))")
        view.style("grid-template-columns", "\(track("inline-start")) \(columns) \(track("inline-end"))")
    }

    /// How deep it keeps clear on each logical side, the page's depth there added; nil where nothing stands over it.
    private func kept(_ direction: LayoutDirection) -> [(String, String?)] {
        let clear = clearance == .none ? nil : SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction)
        return WebCSS.sides(clear).map { ($0, Self.sum($1, depth($0, direction))) }
    }

    private func depth(_ side: String, _ direction: LayoutDirection) -> String? {
        showsDepths ? depths.depth(on: side, direction) : nil
    }

    /// Runs `write`, which pads `view` anew: a scroller standing at its end stands at its new end - what it keeps clear
    /// growing under a keyboard come up - and one elsewhere where it stood. The browser counts across from the side
    /// the document starts on, below nought right to left, and so is the end told: from the start. It says both numbers
    /// in whole pixels, each rounded its own way, so one within a pixel of the end stands at it.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    @MainActor
    static func keepingTheEnd(of view: WebDOMView?, _ write: () -> Void) {
        guard let view else { return write() }
        let across: Double = view.isRightToLeft ? -1 : 1
        let (at, before) = (WebElement.standing(view), WebElement.reach(view))
        let snapped = { (offset: Double, end: Double) in end - offset <= 1 ? end : offset }
        let standing = Point(x: snapped(at.x * across, before.x), y: snapped(at.y, before.y))
        write()
        guard let end = ScrollArithmetic.keptAtEnd(standing, reach: before, now: WebElement.reach(view)) else { return }
        WebRelay.setNumber(view.node, "scrollLeft", end.x * across)
        WebRelay.setNumber(view.node, "scrollTop", end.y)
    }

    /// The browser laid `view` out: at its end in the room it had, it stands at its end in the one it has now, which
    /// the browser keeps for it only as the room grows.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    @MainActor
    static func keepTheEnd(of view: WebDOMView, in room: inout ScrollerRoom) {
        guard WebRelay.isLaidOut(view.node) else { return }
        let across: Double = view.isRightToLeft ? -1 : 1
        let at = WebElement.standing(view)
        let size = Size(
            width: WebRelay.number(of: view.node, "clientWidth"), height: WebRelay.number(of: view.node, "clientHeight"))
        let standing = (offset: Point(x: at.x * across, y: at.y), reach: WebElement.reach(view))
        guard let end = room.turned(to: size, standing: standing, within: 1)?.end else { return }
        WebRelay.setNumber(view.node, "scrollLeft", end.x * across)
        WebRelay.setNumber(view.node, "scrollTop", end.y)
    }

    private static func sum(_ length: String?, _ depth: String?) -> String? {
        guard let depth else { return length }
        guard let length, length != "0px" else { return depth }
        return "calc(\(length) + \(depth))"
    }
}
