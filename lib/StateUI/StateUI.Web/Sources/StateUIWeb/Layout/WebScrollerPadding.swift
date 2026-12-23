// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What stands around a scroller's document, written by one owner so no part overwrites another: the author's padding,
/// and what it keeps clear of what stands over it (`keepClear`) - its page's bars, a keyboard, an inset.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
struct WebScrollerPadding: Equatable {
    var authored: Insets?
    var clearance = Clearance.none

    /// Pads `view`, a list, by all of it, and scrolls an item into view clear of what stands over it.
    @MainActor
    func write(on view: WebDOMView) {
        let direction: LayoutDirection = view.isRightToLeft ? .rightToLeft : .leftToRight
        let whole = clearance == .none ? authored
            : SafeAreaArithmetic.padding(authored ?? Insets(0), keeping: clearance, direction: direction)
        for (side, length) in WebCSS.sides(whole) { view.style("padding-\(side)", length) }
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

    /// How deep it keeps clear on each logical side; nil where nothing stands over it.
    private func kept(_ direction: LayoutDirection) -> [(String, String?)] {
        let clear = clearance == .none ? nil : SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction)
        return WebCSS.sides(clear)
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
}
