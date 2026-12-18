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

    /// The depths by logical side, the start and the end `direction`'s.
    func sides(_ direction: LayoutDirection) -> [String: String] {
        let (start, end) = direction == .rightToLeft ? (right, left) : (left, right)
        return ["inline-start": start, "block-start": top, "inline-end": end, "block-end": bottom].compactMapValues { $0 }
    }
}

/// What pads a scroller's document, written by one owner so no part overwrites another: the author's padding, what it
/// keeps clear of a view over it (`keepClear`), and the depth of its page's bars where it runs under them.
/// Design: docs/design/platforms/web/pages.md#the-safe-area
struct WebScrollerPadding {
    var authored: Insets?
    var clearance = Clearance.none
    var depths = WebPageDepths()

    /// The padding in pixels, the depths of the page's bars aside: the author's with what it keeps clear added.
    func pixels(_ direction: LayoutDirection) -> Insets? {
        clearance == .none ? authored
            : SafeAreaArithmetic.padding(authored ?? Insets(0), keeping: clearance, direction: direction)
    }

    /// Writes the padding and the scroll padding on `view`, which scrolls an item into view clear of what stands over it.
    @MainActor
    func write(on view: WebDOMView) {
        let direction: LayoutDirection = view.isRightToLeft ? .rightToLeft : .leftToRight
        let depth = depths.sides(direction)
        let scroll = clearance == .none ? nil : SafeAreaArithmetic.padding(Insets(0), keeping: clearance, direction: direction)
        for (side, length) in WebCSS.sides(pixels(direction)) { view.style("padding-\(side)", Self.sum(length, depth[side])) }
        for (side, length) in WebCSS.sides(scroll) { view.style("scroll-padding-\(side)", Self.sum(length, depth[side])) }
    }

    private static func sum(_ length: String?, _ depth: String?) -> String? {
        guard let depth else { return length }
        guard let length, length != "0px" else { return depth }
        return "calc(\(length) + \(depth))"
    }
}
