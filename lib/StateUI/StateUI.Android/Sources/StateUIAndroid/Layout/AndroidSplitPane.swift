// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class AndroidSplitPane: AndroidLayoutView {
    var viewport: AndroidSplitPane { self }
    let document = AndroidSplitPaneDocument()
    private(set) var scroller: AndroidScrollView?
    var standingOffset: Point { scroller?.standingOffset ?? .zero }
    private var alignment: Point?

    override init() {
        super.init()
        setLetsInputThrough(true)
        document.setLetsInputThrough(true)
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
            let scroll = AndroidScrollView()
            setChildren([scroll])
            scroll.setItems([AndroidLayoutChild(view: document)])
            scroller = scroll
        } else if !placement.overflows, let scroll = scroller {
            scroll.setItems([])
            setChildren([document])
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

    override func arrange(in bounds: Rect) { (scroller as AndroidLayoutView? ?? document).layout(bounds) }
}

@MainActor
final class AndroidSplitPaneDocument: AndroidLayoutView {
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
