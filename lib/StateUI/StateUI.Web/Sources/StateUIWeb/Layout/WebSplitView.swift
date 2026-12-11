// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A browser viewport with one persistent overflow box for each pane and a focusable divider between neighbors.
/// Design: docs/design/platforms/web/layout.md#a-split-and-its-dividers
@MainActor
final class WebSplitView: WebLayoutView {
    private weak var element: MountedElement?
    let viewport = WebDOMView(tag: "div")
    private let document = WebDOMView(tag: "div")
    override var childContainer: WebDOMView { document }
    private var panes: [UInt64: WebSplitPane] = [:]
    private var arranging = false
    private var alignmentOffset = 0.0

    /// A workspace's surface: it takes its own tabs and group headers dragged over it, telling each where it stands,
    /// and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init()
        WebRelay.takeParts(node)
    }

    init() {
        super.init(arrangement: .layers)
        attribute("class", "stateui-split-view")
        style("position", "relative")
        style("display", "block")
        style("contain", "size")
        viewport.style("position", "absolute")
        viewport.style("inset", "0")
        viewport.style("overflow", "auto")
        viewport.style("direction", "ltr")
        document.style("position", "relative")
        WebRelay.insert(viewport.node, into: node, at: 0)
        WebRelay.insert(document.node, into: viewport.node, at: 0)
        followSize { [weak self] in self?.arrange() }
    }

    func update(_ owner: MountedElement) {
        guard let split = owner.splitPresentation else { return }
        if element == nil {
            split.touchInput = WebRelay.touchScreen > 0
            split.onScreenKeyboardStands = { [weak host = owner.web.host] in (host?.keyboard ?? 0) > 0 }
            split.invalidate = { [weak self] in self?.arrange() }
            split.viewportFrame = { [weak self] mount in self?.viewportFrame(of: mount) }
            viewport.listen("scroll") { [weak host = owner.web.host] in host?.runtime.frames.laidOut() }
        }
        element = owner
        var active: [(WebDOMView, () -> LayoutValues)] = []
        var travelers: [(UInt64, ((LayoutEntry) -> Void)?)] = []
        var stillHeld = Set<UInt64>()
        for child in owner.arrangedChildren {
            guard let part = child.web.placedElement, let control = part.view else { continue }
            let view: WebDOMView
            if control is WebSplitDivider {
                view = control
            } else {
                let pane = panes[child.mount] ?? WebSplitPane(child: control) { [weak host = owner.web.host] in
                    host?.runtime.frames.laidOut()
                }
                panes[child.mount] = pane
                control.setDirection(child.layoutDirection)
                stillHeld.insert(child.mount)
                view = pane
            }
            active.append((view, { [weak part] in part?.element.layoutValues ?? LayoutValues() }))
            travelers.append((child.mount, { [weak part] in part?.enter($0) }))
        }
        let leaving = owner.presentedChildren.compactMap { child -> (UInt64, WebDOMView)? in
            guard child.lifecycle == .exiting else { return nil }
            if let pane = panes[child.mount] {
                stillHeld.insert(child.mount)
                return (child.mount, pane)
            }
            return child.web.view.map { (child.mount, $0) }
        }
        setItems(active, travelers: travelers, leaving: leaving, presented: owner.presentedMounts { $0.mount }.mounts)
        for id in Array(panes.keys) where !stillHeld.contains(id) {
            panes.removeValue(forKey: id)?.release()
        }
        arrange()
    }

    var underHand: Bool { element?.splitPresentation?.isResizing == true }

    override func place(_ view: WebDOMView, _ values: LayoutValues) {}

    override func setLetsInputThrough(_ lets: Bool) {
        super.setLetsInputThrough(lets)
        viewport.attribute("data-lets-through", lets ? "" : nil)
        document.attribute("data-lets-through", lets ? "" : nil)
    }

    func arrange() {
        guard !arranging, !isReleased, let owner = element, let split = owner.splitPresentation else { return }
        arranging = true
        defer { arranging = false }
        let size = measuredRoom(for: split)
        // Where a content's scroller stands: the padding keeping its header clear stands before its first content.
        split.scrollerStanding = { $0.web.view.map { (WebElement.standing($0), WebElement.reach($0)) } }
        let frames = split.places(in: Rect(x: 0, y: 0, width: size.width, height: size.height))
        let offset = owner.layoutDirection == .rightToLeft ? max(0, split.extent.width - size.width) : 0
        let oldScroll = offset != alignmentOffset && size.width > 0 && WebRelay.isLaidOut(node) ? WebRelay.scroll(of: viewport.node) : nil
        viewport.style("overflow", split.extent.width > size.width || split.extent.height > size.height ? "auto" : "visible")
        document.style("width", WebCSS.signedPixels(split.extent.width))
        document.style("height", WebCSS.signedPixels(split.extent.height))
        var namedPanes: [ElementID: String] = [:]
        for child in owner.arrangedChildren { namedPanes[child.id] = panes[child.mount]?.name }
        for (index, child) in owner.arrangedChildren.enumerated() {
            guard let frame = frames[index] else {
                if let pane = panes[child.mount] {
                    pane.setShown(false)
                    places.hide(mount: child.mount)
                }
                continue
            }
            if let handle = child.web.view as? WebSplitDivider {
                let after = child.value(SplitDividerContract.after.token).flatMap(ElementID.init(memberValue:))
                handle.update(child.splitDividerInfo, controls: after.flatMap { namedPanes[$0] }, label: child.accessibilityDescription.label,
                              hasDecoration: !child.arrangedChildren.isEmpty)
                handle.placeDOMFrame(frame)
            } else if let slot = split.slots[index] {
                panes[child.mount]?.place(slot: SplitPanePlacement.viewport(in: slot, showing: frame), childFrame: frame)
            }
        }
        if let current = oldScroll {
            WebRelay.scroll(viewport.node, to: Point(x: current.x + offset - alignmentOffset, y: current.y))
            alignmentOffset = offset
        }
        orderChildren()
        if travels { placing?.arrange(self) }
        keepContentsClear(split)
    }

    /// Hands each panel's content scroller what it keeps clear of its header.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    private func keepContentsClear(_ split: SplitPresentation) {
        split.handClearances({ scroller, clearance, follow in
            let view = scroller.web.view as? WebPageScroller
            view?.keepClear(clearance)
            view?.standingChanged = follow
        }, layOut: { [weak self] in self?.arrange() })
    }

    private func measuredRoom(for split: SplitPresentation) -> Size {
        let initial = WebRelay.size(of: node)
        guard !split.isResizing else { return initial }
        let natural = split.size(width: nil, height: nil)
        func offer(_ width: Double) {
            let height = width > 0 ? split.size(width: width, height: nil).height : natural.height
            let across = max(0, natural.width - padding.start - padding.end)
            let down = max(0, height - padding.top - padding.bottom)
            style("contain-intrinsic-size", "\(WebCSS.signedPixels(across)) \(WebCSS.signedPixels(down))")
        }
        offer(initial.width)
        let room = WebRelay.size(of: node)
        guard room.width != initial.width else { return room }
        offer(room.width)
        return WebRelay.size(of: node)
    }

    override func orderChildren() {
        super.orderChildren()
        for child in children where child is WebSplitDivider {
            child.style("z-index", String(children.count))
        }
    }

    func contentFrame(of mount: UInt64) -> Rect? { panes[mount]?.contentFrame }

    private func viewportFrame(of mount: UInt64) -> SplitPaneFrame? {
        guard let pane = panes[mount], let slot = pane.traveling ?? pane.frame else { return nil }
        return SplitPaneFrame(slot: slot, contentOffset: WebRelay.scroll(of: pane.node),
                              documentOffset: WebRelay.scroll(of: viewport.node))
    }

    override func release() {
        element?.splitPresentation?.invalidate = nil
        element?.splitPresentation?.viewportFrame = nil
        for pane in panes.values { pane.release() }
        panes.removeAll()
        document.release()
        viewport.release()
        super.release()
    }
}
