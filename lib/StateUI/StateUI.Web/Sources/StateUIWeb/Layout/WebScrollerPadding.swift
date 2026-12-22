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

/// What pads a scroller's document, written by one owner so no part overwrites another: the author's padding, what it
/// keeps clear of a view over it (`keepClear`), and the depth of its page's bars where it runs under them.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
struct WebScrollerPadding: Equatable {
    var authored: Insets?
    var clearance = Clearance.none
    var depths = WebPageDepths()
    /// Whether the page's depths stand here: none while a chain at its content keeps the whole clearance in numbers.
    var showsDepths = true

    /// The padding in pixels, the depths of the page's bars aside: the author's with what it keeps clear added.
    func pixels(_ direction: LayoutDirection) -> Insets? {
        clearance == .none ? authored
            : SafeAreaArithmetic.padding(authored ?? Insets(0), keeping: clearance, direction: direction)
    }

    /// Writes the padding and the scroll padding on `view`, which scrolls an item into view clear of what stands over it.
    @MainActor
    func write(on view: WebDOMView) {
        let direction: LayoutDirection = view.isRightToLeft ? .rightToLeft : .leftToRight
        let scroll = clearance == .none ? nil : SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction)
        let depth = { (side: String) in showsDepths ? depths.depth(on: side, direction) : nil }
        for (side, length) in WebCSS.sides(pixels(direction)) {
            view.style("padding-\(side)", Self.sum(length, depth(side)))
        }
        for (side, length) in WebCSS.sides(scroll) {
            view.style("scroll-padding-\(side)", Self.sum(length, depth(side)))
        }
    }

    /// Runs `write`, which pads `view` anew: a scroller standing at its end stands at its new end - what it keeps clear
    /// growing under a keyboard come up - and one elsewhere where it stood.
    /// Design: docs/design/host/layout.md#a-bar-at-the-foot
    @MainActor
    static func keepingTheEnd(of view: WebDOMView, _ write: () -> Void) {
        let (standing, before) = (WebElement.standing(view), WebElement.reach(view))
        write()
        guard let end = ScrollArithmetic.keptAtEnd(standing, reach: before, now: WebElement.reach(view)) else { return }
        WebRelay.setNumber(view.node, "scrollLeft", end.x)
        WebRelay.setNumber(view.node, "scrollTop", end.y)
    }

    private static func sum(_ length: String?, _ depth: String?) -> String? {
        guard let depth else { return length }
        guard let length, length != "0px" else { return depth }
        return "calc(\(length) + \(depth))"
    }
}
