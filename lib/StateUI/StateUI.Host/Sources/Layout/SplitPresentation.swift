// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A split's live arrangement and its transient interaction with a divider.
@_spi(Host) @MainActor public final class SplitPresentation {
    weak var owner: MountedElement?
    var sizing = SplitSizing()
    var placement: SplitPlacement?
    var bounds = Rect.zero
    var direction = LayoutDirection.leftToRight
    var dividers: [ElementID: SplitDividerInfo] = [:]
    var drag: Drag?
    var hovered: ElementID?
    var focused: ElementID?
    var revealing = false
    var lastMotion = ContinuousClock.now
    var idle: Task<Void, Never>?
    var queued = false
    var sent: [UInt64: SplitDividerContext] = [:]
    private var lastRecord: MemberValue?
    /// Whether the committed state is taken again on the next pass, though it did not change: a commit refused.
    var retakes = false
    /// The patch generation applied when a commit's handler answered with a render owed, and the intake counting
    /// them: once a later one stands applied, the answer has landed.
    var answering: (after: Int32, intake: PatchIntake)?

    /// Repositions the existing native children after a preview changes.
    public var invalidate: (() -> Void)?

    /// Reads a pane's standing native slot and scroll offsets when its logical frame is requested.
    public var viewportFrame: ((UInt64) -> SplitPaneFrame?)?

    /// Whether touch supplies the resting affordance before a pointer is used.
    public var touchInput = false


    /// The size the scrollable document needs, including overflowing panes.
    public private(set) var extent = Size.zero
    /// The viewport of each pane in arranged-child order, nil for dividers and hidden panes.
    public private(set) var slots: [Rect?] = []

    /// Whether native placement must follow a drag immediately.
    public var isResizing: Bool { drag != nil }

    init(_ owner: MountedElement) { self.owner = owner }

    private struct Pane: LayoutChild {
        let element: MountedElement
        var values: LayoutValues { element.layoutValues }
        var isShown: Bool { element.standsShown }
        func size(offered width: Double?) -> Size { size(offered: width, height: nil) }
        func size(offered width: Double?, height: Double?) -> Size {
            let measured = element.native.measured(width: values.offer(width), height: values.offerHeight(height))
            return values.sized(measured.size)
        }
        func firstBaseline(offered width: Double?) -> Double? {
            element.native.measured(width: values.offer(width), height: nil).firstBaseline
        }
        var length: GridLength { element.value(ViewContract.splitLength.token).flatMap(GridLength.init(memberValue:)) ?? .fill }
    }

    var orientation: Orientation {
        owner?.value(SplitViewContract.orientation.token).flatMap(Orientation.init(memberValue:)) ?? .horizontal
    }


    /// The room each divider takes: the owner's own, else the default of its kind and look.
    var thickness: Double {
        DividedElementContract.thickness(written: owner?.number(DividedElementContract.dividerThickness.token),
                                         look: owner?.value(DividedElementContract.dividerLook.token))
    }
    private var padding: Insets { owner?.insets(.padding) ?? Insets(0) }


    private func panes(of children: [MountedElement]) -> [Pane] {
        children.filter { $0.type != SplitDividerContract.nodeType }.map { Pane(element: $0) }
    }

    private func takeCommittedState() {
        if let (after, intake) = answering, intake.baseline != after {
            answering = nil
            retakes = true
        }
        let record = owner?.value(SplitViewContract.adjustments.token)
        guard record != lastRecord || retakes else { return }
        retakes = false
        answering = nil
        lastRecord = record
        sizing.apply(record.flatMap([SplitAdjustment].init(memberValue:)) ?? [])
        drag = nil
    }

    /// Measures just the panes, under the width and height proposed by their parent.
    public func size(width: Double?, height: Double?) -> Size {
        takeCommittedState()
        guard let owner else { return .zero }
        let items = panes(of: owner.arrangedChildren)
        return SplitArithmetic.size(of: items, ids: items.map(\.element.placedID), lengths: items.map(\.length),
            orientation: orientation, divider: thickness, sizing: sizing, padding: padding, width: width, height: height)
    }

    /// The panels its layout last left nothing to show in, though the split has room.
    private var shutPanels: Set<ElementID> = []

    /// The panels whose view overflows them, and scrolls in them.
    private(set) var scrollingPanels: Set<ElementID> = []

    /// Whether the split's panels take more room than it has, and scroll in it.
    var scrolls: Bool { extent.width > bounds.width || extent.height > bounds.height }

    /// Whether the split shows nothing of `panel`, one of its children: a share of nought shuts a panel that says no least, its
    /// own margins still taking theirs. A split with no room itself, for a moment or not laid out yet, shuts none.
    public func shuts(_ panel: ElementID) -> Bool { shutPanels.contains(panel) }

    /// The same of the split's child at `index`, as `places` answers them.
    public func shuts(at index: Int) -> Bool {
        guard let children = owner?.arrangedChildren, children.indices.contains(index) else { return false }
        return shuts(children[index].placedID)
    }

    /// Returns native frames in arranged-child order; inactive divider targets have zero area.
    public func places(in room: Rect) -> [Rect?] {
        takeCommittedState()
        guard let owner else { return [] }
        let children = owner.arrangedChildren
        let items = panes(of: children)
        let ids = items.map(\.element.placedID)
        let lengths = items.map(\.length)
        let axis = orientation
        let reading = owner.layoutDirection
        func result(_ sizing: inout SplitSizing) -> SplitPlacement {
            SplitArithmetic.places(of: items, ids: ids, lengths: lengths, orientation: axis, divider: thickness,
                sizing: &sizing, padding: padding, in: room, direction: reading)
        }
        var base = sizing
        var plan = result(&base)
        sizing = base
        if let held = drag {
            if held.original == plan.allocation, bounds == room, reading == direction {
                var preview = held.start
                if preview.resize(held.original, at: held.index, by: held.delta) { plan = result(&preview) }
            } else { drag = nil }
        }
        bounds = room
        direction = reading
        extent = plan.extent
        placement = plan
        let indices = Dictionary(uniqueKeysWithValues: plan.allocation.ids.enumerated().map { ($0.element, $0.offset) })
        var paneIndex = 0
        var infos: [ElementID: SplitDividerInfo] = [:]
        var viewports: [Rect?] = []
        shutPanels.removeAll(keepingCapacity: true)
        scrollingPanels.removeAll(keepingCapacity: true)
        let hasRoom = room.width > 0 && room.height > 0
        let frames: [Rect?] = children.map { child in
            guard child.type == SplitDividerContract.nodeType else {
                viewports.append(plan.slots[paneIndex])
                defer { paneIndex += 1 }
                if let slot = plan.slots[paneIndex], let frame = plan.children[paneIndex] {
                    let shown = SplitPanePlacement.viewport(in: slot, showing: frame)
                    if hasRoom, shown.width <= 0 || shown.height <= 0 { shutPanels.insert(child.placedID) }
                    if SplitPanePlacement(slot: shown, child: frame).overflows { scrollingPanels.insert(child.placedID) }
                }
                return plan.children[paneIndex]
            }
            viewports.append(nil)
            guard let after = child.value(SplitDividerContract.after.token).flatMap(ElementID.init(memberValue:)),
                  let index = indices[after], plan.dividers.indices.contains(index),
                  let range = plan.allocation.deltaRange(at: index) else { return .zero }
            let info = SplitDividerInfo(slot: plan.dividers[index], axis: axis, index: index, lengths: plan.allocation.lengths,
                                        range: range)
            infos[child.id] = info
            return info.hit
        }
        dividers = infos
        slots = viewports
        publishContexts()
        return frames
    }

}
