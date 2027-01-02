// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Children placed: each child's view in its layout, with its place written as CSS.
extension WebElement {
    /// The browser measures a layout again itself; the host writes again the size a custom layout's program says,
    /// and a text bound while the sidebar beside it slides the box it is bound to.
    func invalidateMeasurements() {
        (view as? WebSplitView)?.arrange()
        writeProgramSize()
        standBound()
        // A chain's views measured anew stand otherwise, its holder's own size the same or not.
        if let layers = view as? WebLayoutView, layers.placesByChain { layers.placing?.layOutAgain(layers) }
    }

    /// Stands a text bound while the room around it travels by itself at its bound box, its words in the frame they
    /// rest in; let go, it stands by itself again.
    /// Design: docs/design/platforms/web/pages.md#a-sidebar-sliding-beside-words
    private func standBound() {
        guard let view, let layouts = host?.runtime.travelingLayouts else { return }
        guard let bound = layouts.boundSize(of: element.mount, offered: nil) else {
            guard view.boundBox != nil else { return }
            view.boundBox = nil
            // One whose place travels keeps the frame its travel gives it.
            if layouts.travel(of: element.mount) == nil { view.wordsFrame = nil }
            return
        }
        view.boundBox = bound
        view.wordsFrame = layouts.boundWordsFrame(of: element.mount, box: bound, anchor: element.layoutValues.wordsAnchor)
    }

    /// Writes the size a custom layout's program says as the size CSS takes a contained box to have: as wide as it
    /// says by itself, as tall as it says in the width the browser last gave the box.
    /// Design: docs/design/host/layout.md#a-size-written-on-the-view
    func writeProgramSize() {
        if element.type == .safeAreaInset { return writeInsetChainSize() }
        guard element.type == .layout, let view else { return }
        let said = element.writtenProgramSize()
        view.style("contain-intrinsic-size", said.map { "\(WebCSS.signedPixels($0.width)) \(WebCSS.signedPixels($0.height))" })
        // A size written anew measures otherwise for the layout program placing this one, which writes its own anew.
        guard said != writtenProgramSize else { return }
        writtenProgramSize = said
        // So it does for a chain above whose band or content holds this one.
        host?.placements.sizedAnew(view)
        if let runtime = host?.runtime { element.parent?.viewsSizedAnew(in: runtime)?.native.invalidateMeasurements() }
    }

    func orderChildren() {
        (view as? WebLayoutView)?.orderChildren()
    }

    func layOutAgain() {
        followTheSidesItsContentRunsUnder()
        frame?.stand()
        guard let layout = view as? WebLayoutView else { return }
        layout.placing?.layOutAgain(layout)
    }

    func showGround(_ ground: InsetGround?) {
        (view as? WebLayoutView)?.showGround(ground)
    }

    /// Hands a text its runs, a collection its changed entries and a page structure its pages; else a layout its
    /// children's views in order, each with what its place reads.
    func arrangeChildren() {
        if frame != nil { _ = standingView }
        if let text = view as? WebTextView { return text.setRuns(element.textRuns, over: element.textLook) }
        if let items = view as? WebItemsView { return items.childrenChanged() }
        if arrangePages() { return }
        if let split = view as? WebSplitView { return split.update(element) }
        // A toolbar standing in content shows its own groups, by a bar's rules.
        if let bar = view as? WebBottomToolbar, element.type == .toolbar {
            bar.holder = element
            return bar.show(element.toolbarActions)
        }
        if let holder = (view as? WebButtonView)?.contentLayout ?? (view as? any WebToggling)?.contentLayout {
            let items = [element.controlContent].compactMap { $0?.web.placedElement }
            return holder.setItems(
                items.map { item in (item.view!, { [weak item] in item?.element.layoutValues ?? LayoutValues() }) })
        }
        guard let layout = view as? WebLayoutView else { return }
        let items = element.arrangedChildren.compactMap(\.web.placedElement)
        layout.setItems(
            items.map { item in (item.view!, { [weak item] in item?.element.layoutValues ?? LayoutValues() }) },
            travelers: items.map { item in (item.element.mount, { [weak item] entry in item?.enter(entry) }) },
            leaving: element.presentedChildren.filter { $0.lifecycle == .exiting }.compactMap { child in
                child.web.view.map { (child.mount, $0) }
            },
            presented: element.presentedMounts { $0.web.placedElement?.element.mount }.mounts,
            reading: element.isReadBeforeItsContent
                ? element.inReadingOrder(element.arrangedChildren).compactMap { $0.web.placedElement?.view } : nil)
    }

    /// The element's own size in the room offered, as the browser lays its view out; it tells no first baseline.
    func measured(width: Double?, height: Double?) -> HostChildSize {
        if let split = element.splitPresentation {
            return HostChildSize(size: split.size(width: width, height: height), firstBaseline: nil)
        }
        // A layout its program sizes is measured by the program: its box is size-contained, and the page measures
        // it as none until its size is written.
        // Design: docs/design/platforms/web/layout.md#a-layout-measured-by-its-program
        if element.layoutProgram != nil, view != nil {
            let values = element.layoutValues, padding = element.insets(.padding)
            let inner = values.offer(width).map { max(0, $0 - padding.start - padding.end) }
            let own = element.programSize(inner) ?? Size(width: 0, height: 0)
            let size = Size(width: own.width + padding.start + padding.end, height: own.height + padding.top + padding.bottom)
            return HostChildSize(size: values.sized(size), firstBaseline: nil)
        }
        guard let placed = placedElement?.view else { return HostChildSize(size: .zero, firstBaseline: nil) }
        let size = placed.withOwnWords { WebRelay.fitting(placed.node, width: width) }
        return HostChildSize(size: size, firstBaseline: nil)
    }

    /// The element whose view stands in the layout for this one: itself, or the first with a view of an element with
    /// none.
    var placedElement: WebElement? {
        view != nil ? self : element.arrangedChildren.lazy.compactMap(\.web.placedElement).first
    }
}
