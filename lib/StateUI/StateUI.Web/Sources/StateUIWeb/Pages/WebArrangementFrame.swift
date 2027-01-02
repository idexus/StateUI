// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement of pages with its own insets around it: a CSS grid of a track for each inset along its side and the
/// arrangement in the middle, so the browser allocates the bands as their views size and no page moves one.
/// Design: docs/design/platforms/web/pages.md#an-arrangements-insets
@MainActor
final class WebArrangementFrame: WebDOMView {
    private weak var element: MountedElement?
    private let arrangement: WebDOMView
    private var held: [WebDOMView] = []

    init(around arrangement: WebDOMView, of element: MountedElement) {
        (self.arrangement, self.element) = (arrangement, element)
        super.init(tag: "div")
        attribute("class", "stateui-arrangement-frame")
        // Its sides are physical and CSS counts a grid's columns from the side it reads from: it reads left to right in
        // whatever holds it, and what stands in it says its own direction.
        setDirection(.leftToRight)
        WebRelay.insert(arrangement.node, into: node, at: 0)
    }

    /// Stands the insets as the arrangement holds them now, the outermost taking its side's whole length first; the
    /// frame pads by what stands over the room on each side an inset shows on, which nothing inside keeps clear of again.
    func stand() {
        let insets = (element?.arrangementSides ?? []).compactMap { each in
            each.inset.web.view.map {
                (view: $0, side: each.side, shows: each.shows, overlap: each.overlap, before: each.inset.isReadBeforeItsContent)
            }
        }
        for gone in held where gone !== arrangement && !gone.isReleased && !insets.contains(where: { $0.view === gone }) {
            WebRelay.detach(gone.node)
        }
        // The document holds them as they are read: from the outermost in, the pages, and out again.
        // Design: docs/design/host/layout.md#the-order-an-inset-is-read-in
        let read = insets.filter(\.before).map(\.view) + [arrangement] + insets.reversed().filter { !$0.before }.map(\.view)
        if !held.elementsEqual(read, by: ===) {
            for (index, view) in read.enumerated() { WebRelay.insert(view.node, into: node, at: index) }
        }
        held = read
        let count = { side in insets.filter { $0.side == side }.count }
        let (rows, columns) = (count(.top) + 1 + count(.bottom), count(.left) + 1 + count(.right))
        style("grid-template-rows", Self.tracks(before: count(.top), after: count(.bottom)))
        style("grid-template-columns", Self.tracks(before: count(.left), after: count(.right)))
        // What the insets outside the next one left: the rows and the columns still free, from each end.
        var (top, bottom, left, right) = (1, rows + 1, 1, columns + 1)
        for (place, inset) in insets.enumerated() {
            let (row, column) = switch inset.side {
            case .top: ((top, top + 1), (left, right))
            case .bottom: ((bottom - 1, bottom), (left, right))
            case .left: ((top, bottom), (left, left + 1))
            case .right: ((top, bottom), (right - 1, right))
            }
            inset.view.style("grid-row", "\(row.0) / \(row.1)")
            inset.view.style("grid-column", "\(column.0) / \(column.1)")
            inset.view.attribute("data-side", inset.side.runsAcross ? "across" : "down")
            // The last written is drawn over those inside it, whatever order the page reads them in.
            inset.view.style("z-index", String(insets.count - place))
            standAtItsEdge(inset.view, inset.side, overlap: inset.overlap)
            switch inset.side {
            case .top: top += 1
            case .bottom: bottom -= 1
            case .left: left += 1
            case .right: right -= 1
            }
        }
        arrangement.style("grid-row", "\(top) / \(bottom)")
        arrangement.style("grid-column", "\(left) / \(right)")
        var pads: [String] = []
        for (name, side) in [("top", RoomSide.top), ("left", .left), ("bottom", .bottom), ("right", .right)] {
            let shows = insets.contains { $0.side == side && $0.shows }
            if shows { pads.append(name) }
            style("padding-\(name)", shows ? "var(--stateui-over-\(name))" : nil)
        }
        attribute("data-pads", pads.isEmpty ? nil : pads.joined(separator: " "))
    }

    /// Holds `view` to its outer edge, what it leaves reaching `overlap` over it: a margin below nothing on the inner
    /// side, which its track counts and never to less than nothing - so at most the view's own depth.
    private func standAtItsEdge(_ view: WebDOMView, _ side: RoomSide, overlap: Double) {
        view.style("align-self", side == .top ? "start" : side == .bottom ? "end" : nil)
        view.style("justify-self", side == .left ? "start" : side == .right ? "end" : nil)
        for (name, outer) in [("bottom", RoomSide.top), ("right", .left), ("top", .bottom), ("left", .right)] {
            view.style("margin-\(name)", side == outer && overlap > 0 ? WebCSS.signedPixels(-overlap) : nil)
        }
    }

    private static func tracks(before: Int, after: Int) -> String {
        (Array(repeating: "auto", count: before) + ["minmax(0, 1fr)"] + Array(repeating: "auto", count: after))
            .joined(separator: " ")
    }
}
