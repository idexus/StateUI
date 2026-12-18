// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class WinUISplitPane: WinUILayoutView {
    var viewport: WinUISplitPane { self }
    private(set) var scroller: WinUIScrollView?

    /// Whether a press where its scroller's content leaves it empty reaches what stands beneath the split.
    var letsPressesThrough = false {
        didSet { scroller?.letPressesThrough(letsPressesThrough) }
    }
    var standingOffset: Point { scroller?.standing.offset ?? .zero }
    let document = WinUISplitPaneDocument()
    private var alignment: Point?

    override init() {
        super.init()
        document.placingLayout = self
        setChildren([document])
    }

    /// Whether its element stands shown; the pane shows while the arrangement places it too.
    var isElementShown = true {
        didSet { setShown(isElementShown && isPlaced) }
    }
    private var isPlaced = true

    func present(_ placement: SplitPanePlacement?) {
        if isPlaced != (placement != nil) {
            isPlaced = placement != nil
            setShown(isElementShown && isPlaced)
        }
        guard let placement else { return }
        document.present(placement)
        if placement.overflows, scroller == nil {
            let scroll = WinUIScrollView()
            scroll.letPressesThrough(letsPressesThrough)
            setChildren([scroll])
            scroll.placingLayout = self
            scroll.setItems([WinUILayoutChild(view: document)])
            scroller = scroll
        } else if !placement.overflows, let scroll = scroller {
            scroll.setItems([])
            setChildren([document])
            document.placingLayout = self
            scroller = nil
            alignment = nil
        }
        guard let scroller, placement.offset != alignment else { return }
        let target = placement.offset(following: scroller.standing.offset, from: alignment)
        alignment = placement.offset
        scroller.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic,
                       horizontalBar: .automatic, offset: target)
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { document.contentSize(width: width, height: height) }

    override func arrange(in bounds: Rect) { (scroller as WinUILayoutView? ?? document).layout(bounds) }
}

@MainActor
final class WinUISplitPaneDocument: WinUILayoutView {
    private var content = Rect.zero
    private var extent = Size.zero

    func present(_ placement: SplitPanePlacement) {
        guard content != placement.content || extent != placement.extent else { return }
        content = placement.content
        extent = placement.extent
        invalidateMeasurements()
        invalidateArrange()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { extent }
    override func arrange(in bounds: Rect) { items.first?.view.layout(content) }
}
