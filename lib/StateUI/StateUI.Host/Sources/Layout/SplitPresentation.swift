// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A split's live arrangement and its transient interaction with a divider.
@_spi(Host) @MainActor public final class SplitPresentation {
    weak var owner: MountedElement?
    var sizing = SplitSizing()
    var sizings: [SplitNodeID: SplitSizing] = [:]
    var placement: SplitPlacement?
    var surface: SplitWorkspacePlacement?
    var carrying: Carry?
    var askedVariant: SplitVariant?
    var placedOnce = false
    var bounds = Rect.zero
    var direction = LayoutDirection.leftToRight
    var dividers: [ElementID: SplitDividerInfo] = [:]
    var drag: Drag?
    var hovered: ElementID?
    var focused: ElementID?
    /// The group whose content the focus stood in when last told; nil where it stood in none.
    var focusGroup: SplitNodeID?
    var revealing = false
    var lastMotion = ContinuousClock.now
    var idle: Task<Void, Never>?
    var queued = false
    var sent: [UInt64: SplitDividerContext] = [:]
    private var lastRecord: MemberValue?
    private var lastArrangement: SplitWorkspaceArrangement?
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

    /// Whether an on-screen keyboard stands over the window now, as the host's toolkit tells it.
    public var onScreenKeyboardStands: () -> Bool = { false }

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

    /// The workspace tree this presentation lays out; nil for a split view's own panes.
    var arrangement: SplitWorkspaceArrangement? {
        guard owner?.type == SplitWorkspaceContract.nodeType else { return nil }
        return owner?.value(SplitWorkspaceContract.arrangement.token).flatMap(SplitWorkspaceArrangement.init(memberValue:))
    }

    /// The room each divider takes: the owner's own, else the default of its kind and look.
    var thickness: Double {
        DividedElementContract.thickness(written: owner?.number(DividedElementContract.dividerThickness.token),
                                         of: owner?.type ?? SplitViewContract.nodeType,
                                         style: owner?.value(DividedElementContract.dividerStyle.token))
    }
    private var padding: Insets { owner?.insets(.padding) ?? Insets(0) }

    /// The room between each of a workspace's panel headers and its content; nought unless set.
    var headerSpacing: Double { owner?.number(SplitWorkspaceContract.headerSpacing.token) ?? 0 }

    private func panes(of children: [MountedElement]) -> [Pane] {
        children.filter { $0.type != SplitDividerContract.nodeType }.map { Pane(element: $0) }
    }

    private func takeCommittedState() {
        if let (after, intake) = answering, intake.baseline != after {
            answering = nil
            retakes = true
        }
        if let arrangement {
            guard arrangement != lastArrangement || retakes else { return }
            retakes = false
            answering = nil
            lastArrangement = arrangement
            let branches = SplitWorkspaceArithmetic.commit(arrangement, into: &sizings)
            if let held = drag, let branch = held.branch, !branches.contains(branch) { drag = nil }
            return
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
        if let arrangement {
            let measure = measurer(of: owner.arrangedChildren)
            return SplitWorkspaceArithmetic.size(of: arrangement, padding: padding, width: width, height: height,
                                                 dividerThickness: thickness, headerSpacing: headerSpacing, measure: measure)
        }
        let items = panes(of: owner.arrangedChildren)
        return SplitArithmetic.size(of: items, ids: items.map(\.element.id), lengths: items.map(\.length),
            orientation: orientation, divider: thickness, sizing: sizing, padding: padding, width: width, height: height)
    }

    /// Returns native frames in arranged-child order; inactive divider targets have zero area.
    public func places(in room: Rect) -> [Rect?] {
        takeCommittedState()
        guard let owner else { return [] }
        if let arrangement { return places(of: arrangement, in: room, owner: owner) }
        let children = owner.arrangedChildren
        let items = panes(of: children)
        let ids = items.map(\.element.id)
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
        let frames: [Rect?] = children.map { child in
            guard child.type == SplitDividerContract.nodeType else {
                viewports.append(plan.slots[paneIndex])
                defer { paneIndex += 1 }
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

    /// What each panel's content scroller keeps clear as the surface last placed them: its header's depth where the
    /// content reaches under it, nothing where it does not - what a host hands each scroller once its children stand.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    /// A scroller handed something to keep clear before, and no longer a content's, is handed nothing once.
    public func takeClearances() -> [(scroller: MountedElement, clearance: Clearance)] {
        var handed: [(scroller: MountedElement, clearance: Clearance)] = []
        if let surface, let arrangement, let owner {
            let contents = Set(Self.contents(of: arrangement.root))
            handed = owner.arrangedChildren.compactMap { child in
                guard contents.contains(child.id), let scroller = child.pageScroller else { return nil }
                return (scroller, surface.clearances[child.id] ?? .none)
            }
        }
        let now = Set(handed.map { ObjectIdentifier($0.scroller) })
        let left = keepingClear.compactMap { $0.value.object }.filter { !now.contains(ObjectIdentifier($0)) }
        keepingClear = Dictionary(uniqueKeysWithValues: handed.filter { $0.clearance != .none }.map {
            (ObjectIdentifier($0.scroller), Weak($0.scroller))
        })
        return handed + left.map { ($0, .none) }
    }

    /// The scrollers last handed something to keep clear.
    private var keepingClear: [ObjectIdentifier: Weak<MountedElement>] = [:]

    /// Where a content's scroller stands, as its host reads it - which the host gives the presentation - so a panel's
    /// header shows its edge while the content's rows pass under it.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    public var scrollerStanding: (@MainActor (MountedElement) -> (offset: Point, reach: Point)?)?

    /// Hands each content's scroller what it keeps clear (`takeClearances`) and a follower its moves call, which lays
    /// the panels out again by `layOut` when a header's edge turns (`edgeTurned`) and only then; a scroller handed
    /// nothing to keep clear is handed no follower.
    public func handClearances(
        _ hand: (_ scroller: MountedElement, _ clearance: Clearance, _ follow: (@MainActor () -> Void)?) -> Void,
        layOut: @escaping @MainActor () -> Void
    ) {
        for (scroller, clearance) in takeClearances() {
            var follow: (@MainActor () -> Void)?
            if clearance != .none {
                follow = { [weak self] in
                    guard let self, edgeTurned() else { return }
                    layOut()
                }
            }
            hand(scroller, clearance, follow)
        }
    }

    /// The contents under their headers whose rows passed under them as the panels were last placed.
    private var edged: Set<ElementID> = []

    /// Whether the contents whose rows pass under their headers are other than the panels were last placed with: the
    /// host lays them out again then alone, as a scroller moves.
    public func edgeTurned() -> Bool {
        guard let owner else { return false }
        let children = owner.arrangedChildren
        return edged(children, under: Self.underHeader(children)) != edged
    }

    /// Of the places in `under`, those whose rows pass under the header (`ToolbarEdge.covers`): content scrolling
    /// none always; content whose scroller its host does not read, never.
    private func edged(_ children: [MountedElement], under: Set<ElementID>) -> Set<ElementID> {
        Set(children.compactMap { child in
            guard under.contains(child.id) else { return nil }
            guard let scroller = child.pageScroller else { return child.id }
            guard let standing = scrollerStanding?(scroller) else { return nil }
            return ToolbarEdge.top.covers(contentRunsUnder: true, scroller: standing) ? child.id : nil
        })
    }

    /// Every group's content place in `node`.
    private static func contents(of node: SplitWorkspaceNode) -> [ElementID] {
        switch node {
        case .group(let group): group.content.map { [$0] } ?? []
        case .branch(let branch): branch.children.flatMap { contents(of: $0.content) }
        }
    }

    /// The places whose content reaches under its panel's header: each whose content ignores the top of its safe area
    /// - the place holds the content an author wrote as its one child.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    static func underHeader(_ children: [MountedElement]) -> Set<ElementID> {
        Set(children.compactMap { $0.arrangedChildren.first?.ignoresSafeArea.contains(.top) == true ? $0.id : nil })
    }

    private func measurer(of children: [MountedElement]) -> SplitWorkspaceArithmetic.Measure {
        let byID = Dictionary(children.map { ($0.id, Pane(element: $0)) }, uniquingKeysWith: { first, _ in first })
        return { id, width, height in byID[id]?.size(offered: width, height: height) ?? .zero }
    }

    private func places(of arrangement: SplitWorkspaceArrangement, in room: Rect, owner: MountedElement) -> [Rect?] {
        let children = owner.arrangedChildren
        // The room's own proportion picks the arrangement; a first look waits for the one it picks; an on-screen
        // keyboard's cover is no part of it. Design: docs/design/host/workspace.md#two-arrangements
        if let shown = arrangement.variant {
            let wanted: SplitVariant = room.width > room.height ? .landscape : room.height > room.width ? .portrait : shown
            if wanted != shown, !(placedOnce && onScreenKeyboardStands()) {
                if askedVariant != wanted { ask(wanted, of: owner) }
                if !placedOnce { return children.map { _ in nil } }
            } else {
                askedVariant = nil
            }
        }
        placedOnce = true
        let measure = measurer(of: children)
        let reading = owner.layoutDirection
        let under = Self.underHeader(children)
        let edges = edged(children, under: under)
        edged = edges
        var plan = SplitWorkspaceArithmetic.places(of: arrangement, in: room, padding: padding, direction: reading,
                                                 sizings: &sizings, dividerThickness: thickness, headerSpacing: headerSpacing,
                                                 underHeader: under, edged: edges, measure: measure)
        if let held = drag, let branch = held.branch {
            if plan.allocations[branch] == held.original, bounds == room, reading == direction {
                var preview = held.start
                if preview.resize(held.original, at: held.index, by: held.delta) {
                    var scratch = sizings
                    plan = SplitWorkspaceArithmetic.places(of: arrangement, in: room, padding: padding, direction: reading,
                                                         sizings: &scratch, preview: (branch, preview),
                                                         dividerThickness: thickness, headerSpacing: headerSpacing,
                                                         underHeader: under, edged: edges, measure: measure)
                }
            } else { drag = nil }
        }
        bounds = room
        direction = reading
        extent = plan.extent
        surface = plan
        var infos: [ElementID: SplitDividerInfo] = [:]
        var viewports: [Rect?] = []
        let preview = previewFrame(of: arrangement, in: room, measure: measure)
        let frames: [Rect?] = children.map { child in
            guard child.type == SplitDividerContract.nodeType else {
                let place = child.id == arrangement.preview ? preview : plan.places[child.id]
                viewports.append(place)
                return place
            }
            viewports.append(nil)
            guard let divider = plan.dividers[child.id], let range = divider.allocation.deltaRange(at: divider.index)
            else { return .zero }
            let info = SplitDividerInfo(slot: divider.slot, axis: divider.allocation.orientation, index: divider.index,
                                        lengths: divider.allocation.lengths, range: range, branch: divider.branch)
            infos[child.id] = info
            return info.hit
        }
        dividers = infos
        slots = viewports
        publishContexts()
        return frames
    }

    private func ask(_ wanted: SplitVariant, of owner: MountedElement) {
        askedVariant = wanted
        Task { @MainActor [weak owner] in
            guard let owner, owner.lifecycle == .active, let tree = owner.tree,
                  let handler = owner.handler(SplitWorkspaceContract.variantChanged.token) else { return }
            tree.raise(handler, [wanted.memberValue])
        }
    }
}

extension MountedElement {
    /// The workspace whose panel header this element - a panel's content - stands under, which places it again as the
    /// edges it ignores the safe area on change; nil for any other element.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    public var headerWorkspace: MountedElement? {
        guard let place = parent, place.arrangedChildren.first === self, let workspace = place.parent,
              workspace.type == .splitWorkspace else { return nil }
        return workspace
    }
}
