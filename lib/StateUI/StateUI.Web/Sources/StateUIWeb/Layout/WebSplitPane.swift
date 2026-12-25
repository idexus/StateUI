// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The viewport of one panel. The same DOM nodes stand whether the panel fits or scrolls.
@MainActor
final class WebSplitPane: WebDOMView {
    private let document = WebDOMView(tag: "div")
    private(set) weak var child: WebDOMView?
    private var previousOffset: Point?
    private(set) var frame: Rect?
    private(set) var contentFrame = Rect.zero
    var name: String { "stateui-split-pane-\(serial)" }

    init(child: WebDOMView, onScroll: @escaping @MainActor () -> Void) {
        self.child = child
        super.init(tag: "div")
        attribute("id", name)
        style("position", "absolute")
        style("overflow", "auto")
        style("direction", "ltr")
        document.style("position", "relative")
        // The pane travels from here on, and the split's arithmetic has the child's margins and its most in the frame it gives.
        child.leaveLayout()
        child.stoodInALayout = true
        WebRelay.insert(document.node, into: node, at: 0)
        WebRelay.insert(child.node, into: document.node, at: 0)
        listen("scroll", onScroll)
    }

    /// `isShut`: whether the split shows nothing of the panel (`SplitPresentation.shuts`), which then keeps no keyboard and takes none.
    func place(slot: Rect, childFrame: Rect, isShut: Bool) {
        let pane = SplitPanePlacement(slot: slot, child: childFrame)
        let oldScroll = pane.offset != previousOffset && WebRelay.isLaidOut(node) ? WebRelay.scroll(of: node) : nil
        attribute("inert", isShut ? "" : nil)
        let overflows = pane.extent.width > slot.width || pane.extent.height > slot.height
        style("overflow", isShut ? "hidden" : overflows ? "auto" : "visible")
        frame = slot
        contentFrame = pane.content
        setShown(true)
        placeDOMFrame(slot)
        document.style("width", WebCSS.signedPixels(pane.extent.width))
        document.style("height", WebCSS.signedPixels(pane.extent.height))
        child?.placeDOMFrame(pane.content)
        child?.standsInAPane = true
        // Turned and scaled about the middle of the size it has now.
        if let child, child.ownDrawing != .identity {
            let reach = 2 * child.reach
            child.writeTransform(size: Size(width: pane.content.width + reach, height: pane.content.height + reach))
        }
        if let current = oldScroll {
            WebRelay.scroll(node, to: pane.offset(following: current, from: previousOffset))
            previousOffset = pane.offset
        }
    }

    override func release() {
        document.release()
        super.release()
    }
}

extension WebDOMView {
    /// A frame already placed by the common layout: only physical coordinates reach the browser, and the view stands
    /// in that frame whatever least its own look gives it - an editor's lines - as a platform's view in a pane does.
    func placeDOMFrame(_ frame: Rect) {
        style("position", "absolute")
        style("left", WebCSS.signedPixels(frame.x))
        style("top", WebCSS.signedPixels(frame.y))
        style("width", WebCSS.signedPixels(frame.width))
        style("height", WebCSS.signedPixels(frame.height))
        style("min-width", "0")
        style("min-height", "0")
    }
}
