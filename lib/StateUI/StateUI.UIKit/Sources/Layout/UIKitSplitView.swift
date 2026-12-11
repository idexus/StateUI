// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class UIKitSplitView: UIKitLayoutView, UIScrollViewDelegate {
    private let viewport = UIScrollView()
    var drawingSurface: UIView { viewport }
    private let panes = SplitViewports<UIKitSplitViewport>()
    weak var split: SplitPresentation?

    override init() {
        super.init()
        places.isOverlay = { [weak self] mount in self?.panes[mount] == nil }
        viewport.delegate = self
        viewport.contentInsetAdjustmentBehavior = .never
        addSubview(viewport)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// A workspace's surface: it takes its own tabs and group headers dragged over it, and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init()
        addInteraction(UIDropInteraction(delegate: partDrops))
    }

    private lazy var partDrops = UIKitWorkspacePartDrops(surface: self)

    func connect(_ split: SplitPresentation) {
        if self.split !== split {
            split.touchInput = true
            split.onScreenKeyboardStands = { [weak self] in
                guard let screen = self?.window?.screen else { return false }
                return UIKitKeyboardPlace.stands(on: screen)
            }
        }
        self.split = split
        split.viewportFrame = { [weak self] mount in
            guard let self, let pane = panes[mount] else { return nil }
            return SplitPaneFrame(slot: pane.placedFrame,
                contentOffset: Point(x: pane.contentOffset.x, y: pane.contentOffset.y),
                documentOffset: Point(x: viewport.contentOffset.x, y: viewport.contentOffset.y))
        }
        split.invalidate = { [weak self] in
            self?.setNeedsLayout()
            self?.layoutIfNeeded()
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        split?.size(width: width, height: height) ?? .zero
    }

    override var childrenHost: UIView { viewport }
    override var placingUnderHand: Bool { split?.isResizing == true }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { laidOut?() }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        if passesBeside, (hit === viewport || hit is UIKitSplitViewport),
           (hit as? UIScrollView)?.isScrollEnabled == false { return nil }
        return hit
    }

    override func keep(_ leaving: [(mount: UInt64, view: UIView)], presented: [UInt64]) {
        let changed = leaving.map(\.mount) != self.leaving.map(\.mount)
        super.keep(leaving, presented: presented)
        if changed { standChildren() }
    }

    override func followChildrenHost() {
        if viewport.superview !== super.childrenHost { super.childrenHost.addSubview(viewport) }
    }

    override func standChildren() {
        panes.keep(mounts: items.map(\.mount), exiting: leaving.map(\.mount))
        let mounts = items.map(\.mount) + leaving.map(\.mount)
        let retained = Set(mounts.compactMap { panes[$0] }.map(ObjectIdentifier.init))
        for pane in viewport.subviews where pane is UIKitSplitViewport && !retained.contains(ObjectIdentifier(pane)) {
            pane.removeFromSuperview()
        }
        for kept in leaving {
            panes[kept.mount]?.isUserInteractionEnabled = false
            panes[kept.mount]?.accessibilityElementsHidden = true
        }
        for item in items {
            if let handle = item.view as? UIKitSplitDivider {
                if handle.superview !== viewport { viewport.addSubview(handle) }
            } else {
                let pane = panes.pane(for: item.mount) { UIKitSplitViewport() }
                pane.delegate = self
                pane.isUserInteractionEnabled = true
                pane.accessibilityElementsHidden = false
                if pane.superview !== viewport { viewport.addSubview(pane) }
                if item.view.superview !== pane { pane.addSubview(item.view) }
            }
        }
        for view in viewport.subviews where view is UIKitSplitDivider && !items.contains(where: { $0.view === view }) {
            view.removeFromSuperview()
        }
        orderChildren()
    }

    override func orderChildren() {
        let handles = Dictionary(uniqueKeysWithValues: items.compactMap { item in
            (item.view as? UIKitSplitDivider).map { (item.mount, $0) }
        })
        let ordered: [UIView] = mountsInDrawingOrder(placedBy: []).compactMap { mount in
            if let pane = panes[mount] { return pane }
            return handles[mount]
        }
        stand(ordered, in: viewport)
    }

    override func arrange(in bounds: Rect) {
        guard let split else { return }
        split.scrollerStanding = { ($0.uiKit.view as? UIKitPageScroller)?.standing }
        viewport.frame = self.bounds
        let frames = split.places(in: bounds)
        viewport.contentSize = CGSize(width: split.extent.width, height: split.extent.height)
        viewport.isScrollEnabled = viewport.contentSize.width > bounds.width || viewport.contentSize.height > bounds.height
        viewport.clipsToBounds = viewport.isScrollEnabled
        for (index, item) in items.enumerated() where frames.indices.contains(index) {
            if let handle = item.view as? UIKitSplitDivider {
                handle.refresh()
                let frame = frames[index] ?? .zero
                place(item, at: frame)
            } else if let pane = panes[item.mount] {
                guard let frame = frames[index], let slot = split.slots[index] else {
                    pane.isHidden = true
                    places.hide(mount: item.mount)
                    continue
                }
                pane.isHidden = false
                let visible = SplitPanePlacement.viewport(in: slot, showing: frame)
                let local = SplitPanePlacement(slot: visible, child: frame)
                let oldOffset = pane.contentOffset
                places.place(pane, mount: item.mount, at: visible, values: item.values, natural: { item.size(offered: nil) }, enter: item.enter)
                pane.contentSize = CGSize(width: local.extent.width, height: local.extent.height)
                pane.isScrollEnabled = local.extent.width > visible.width || local.extent.height > visible.height
                pane.clipsToBounds = pane.isScrollEnabled
                if let placed = item.placed { placed.placedFrame = local.content }
                else { item.view.frame = local.content.splitCG }
                pane.follow(local, from: oldOffset)
            }
        }
        // A panel's content under its header keeps it clear, its header's edge following its rows.
        // Design: docs/design/host/workspace.md#content-under-a-header
        split.handClearances({ scroller, clearance, follow in
            let view = scroller.uiKit.view as? UIKitPageScroller
            view?.keepClear(clearance)
            view?.standingChanged = follow
        }, layOut: { [weak self] in self?.setNeedsLayout() })
    }
}

@MainActor
private final class UIKitSplitViewport: UIScrollView, PlacedView {
    private var alignmentOffset: Point?
    var placedFrame: Rect {
        get { Rect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height) }
        set { frame = newValue.splitCG }
    }

    init() {
        super.init(frame: .zero)
        contentInsetAdjustmentBehavior = .never
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// A workspace's surface: it takes its own tabs and group headers dragged over it, and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init()
        addInteraction(UIDropInteraction(delegate: partDrops))
    }

    private lazy var partDrops = UIKitWorkspacePartDrops(surface: self)

    func follow(_ placement: SplitPanePlacement, from origin: CGPoint) {
        guard alignmentOffset != placement.offset else { return }
        let target = placement.offset(following: Point(x: origin.x, y: origin.y), from: alignmentOffset)
        contentOffset = CGPoint(x: max(0, min(target.x, contentSize.width - bounds.width)),
                                y: max(0, min(target.y, contentSize.height - bounds.height)))
        alignmentOffset = placement.offset
    }
}

extension Rect {
    var splitCG: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}
/// The drops a workspace's surface takes: a part of its own, moved within it - the move the part's drag tells.
@MainActor
final class UIKitWorkspacePartDrops: NSObject, UIDropInteractionDelegate {
    private weak var surface: UIView?

    init(surface: UIView) {
        self.surface = surface
    }

    /// Whether the drag is of a part of this workspace.
    func takes(_ session: any UIDropSession) -> Bool {
        guard let surface, let source = session.localDragSession?.localContext as? UIView else { return false }
        return source.isDescendant(of: surface)
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool { takes(session) }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession) -> UIDropProposal {
        UIDropProposal(operation: takes(session) ? .move : .forbidden)
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {}
}
#endif
