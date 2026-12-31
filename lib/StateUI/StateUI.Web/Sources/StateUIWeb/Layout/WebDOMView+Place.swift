// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view in a layout whose children travel: it stands where the browser lays it out - its slot - or is drawn where
/// its place stands on the way there, the room it takes in its layout the slot's all the while.
/// Design: docs/design/platforms/web/layout.md#places-that-travel
extension WebDOMView: PlacedView {
    /// What a layout writes of a child's place in its flow, beside its size.
    private static let flowStyles = ["grid-area", "grid-row", "grid-column", "max-width", "max-height", "justify-self", "align-self", "flex"]
        + WebCSS.sides(nil, margin: true).map { "margin-\($0.side)" }

    /// Goes to another layout: nothing the one before wrote of its place stays on the view - its corner, its cell, its margins, its
    /// most, its alignment, where it stood there and its travel. The next writes its own.
    /// Design: docs/design/platforms/web/layout.md#a-childs-place
    func leaveLayout() {
        placingLayout = nil
        if placedByRun != nil || standsByChain || standsInAPane || standsInAnArea { standInTheFlow() }
        for name in Self.flowStyles { style(name, nil) }
        slot = nil
        guard traveling != nil || travelOffset != nil || !overridden.isEmpty else { return }
        traveling = nil
        travels(to: nil)
        wordsFrame = nil
        writePlace()
    }

    /// Lets go of the place a run, a chain, a split's panel or an area stood the view at: drawn as transparent as the author wrote
    /// alone, the run's move and layer gone, by its own positioning again - a layered layout the box its children stand in.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    func standInTheFlow() {
        (placedByRun, placedFromRight) = (nil, false)
        (standsByChain, standsInAPane, standsInAnArea) = (false, false, false)
        drawInRun(nil, size: nil)
        style("will-change", nil)
        setOpacity(opacity)
        style("position", (self as? WebLayoutView)?.arrangement == .layers ? "relative" : nil)
        for name in ["top", "left", "right", "bottom"] { style(name, nil) }
    }

    var placedFrame: Rect {
        get { traveling ?? slot ?? Rect(x: 0, y: 0, width: 0, height: 0) }
        set {
            let drawn: Rect? = newValue == slot ? nil : newValue
            guard drawn != traveling else { return }
            traveling = drawn
            placingLayout?.placing?.moved(self)
        }
    }

    /// Draws the view where its place stands: moved from its slot, at the size the place passes through.
    func writePlace() {
        guard let traveling, let slot else {
            clearSizeOverride()
            travelOffset = nil
            return writeTransform()
        }
        // A size within half a pixel of the slot's is the slot's - the host layer's own measure of a box only moving,
        // whose words it holds as they stand: a box a fraction narrower than its words would break them a line short.
        let sized = abs(traveling.width - slot.width) > 0.5 || abs(traveling.height - slot.height) > 0.5
        if sized {
            override(width: traveling.width, height: traveling.height, slot: slot)
        } else {
            clearSizeOverride()
        }
        let width = sized ? traveling.width : slot.width
        let fromEnd = isRightToLeft && styled("position") != "absolute"
        travelOffset = (traveling.x - (fromEnd ? slot.x + slot.width - width : slot.x), traveling.y - slot.y)
        writeTransform(size: sized ? Size(width: traveling.width, height: traveling.height) : nil)
    }

    /// Gives the view its own CSS back where a traveling place wrote over it - the size it is bound to, if any, in
    /// its layout's flow.
    func clearSizeOverride() {
        for name in overridden.sorted() { WebRelay.setStyle(node, name, styled(name)) }
        overridden = []
        if let boundBox { write(size: boundBox) }
    }

    /// The size the place passes through, its end margins making up the rest of the slot.
    private func override(width: Double, height: Double, slot: Rect) {
        let n: (Double) -> String = WebCSS.signedPixels
        write(size: Size(width: width, height: height))
        write([
            ("margin-inline-end", "calc(\(styled("margin-inline-end") ?? "0px") + \(n(slot.width - width)))"),
            ("margin-block-end", "calc(\(styled("margin-block-end") ?? "0px") + \(n(slot.height - height)))"),
        ])
    }

    /// Stands the box at `size`, whatever least or most its layout gives it.
    private func write(size: Size) {
        let n: (Double) -> String = WebCSS.signedPixels
        write([("width", n(size.width)), ("height", n(size.height)), ("min-width", "0"), ("min-height", "0"),
               ("max-width", "none"), ("max-height", "none")])
    }

    private func write(_ styles: [(String, String)]) {
        for (name, value) in styles {
            overridden.insert(name)
            WebRelay.setStyle(node, name, value)
        }
    }

    /// The browser lays the view out itself: its box there now, as its layout gives it - no transform drawing it
    /// elsewhere or at another size.
    var laidOutSize: Size {
        let box = WebRelay.places([(node, node)]).first ?? nil
        return Size(width: box?.width ?? 0, height: box?.height ?? 0)
    }

    /// The width of the box its words' frame is given in: the size it is bound to, else its place's.
    var wordsBoxWidth: Double {
        boundBox?.width ?? placedFrame.width
    }
}

extension WebDOMView: FadingView {}
