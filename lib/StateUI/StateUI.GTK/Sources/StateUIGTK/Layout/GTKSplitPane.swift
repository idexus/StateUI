// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class GTKSplitPane {
    let viewport = GTKScrollView()
    let document = GTKSplitPaneDocument()
    private var alignment: Point?
    /// The bars the pane shows: none while its child fits, so GTK's scroller asks no room for a bar and the pane stands
    /// no taller than its place; and it cuts nothing then, as a pane that does not scroll.
    /// Design: docs/design/platforms/gtk/layout.md#scrolling
    private var bars = ScrollIndicatorVisibility.never

    init() {
        viewport.apply(orientations: .all, padding: Insets(0), verticalBar: bars, horizontalBar: bars, offset: nil)
        viewport.scroller.clips(false)
        viewport.setItems([GTKLayoutChild(view: document)])
    }

    /// Whether its element stands shown; the pane shows while the arrangement places it too.
    var isElementShown = true {
        didSet { viewport.setShown(isElementShown && isPlaced) }
    }
    private var isPlaced = true

    func present(_ placement: SplitPanePlacement?) {
        if isPlaced != (placement != nil) {
            isPlaced = placement != nil
            viewport.setShown(isElementShown && isPlaced)
        }
        guard let placement else { return }
        document.present(placement)
        let shown: ScrollIndicatorVisibility = placement.overflows ? .automatic : .never
        if shown != bars {
            bars = shown
            viewport.apply(orientations: .all, padding: Insets(0), verticalBar: bars, horizontalBar: bars, offset: nil)
            viewport.scroller.clips(placement.overflows)
        }
        guard placement.offset != alignment else { return }
        let target = placement.offset(following: viewport.standing.offset, from: alignment)
        alignment = placement.offset
        viewport.apply(orientations: .all, padding: Insets(0), verticalBar: bars, horizontalBar: bars, offset: target)
    }
}

@MainActor
final class GTKSplitPaneDocument: GTKLayoutView {
    private var content = Rect.zero
    private var extent = Size.zero

    func present(_ placement: SplitPanePlacement) {
        guard content != placement.content || extent != placement.extent else { return }
        content = placement.content
        extent = placement.extent
        invalidateMeasurements()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { extent }
    override func arrange(in bounds: Rect) { items.first?.view.layout(content) }
}
