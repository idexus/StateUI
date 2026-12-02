// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension SplitPresentation {
    /// A tab or group the hand carries: what it is, where the hand took it, and the destination it stands over.
    struct Carry {
        let source: SplitSource
        let mount: UInt64
        let from: Point
        var target: SplitTarget?
    }

    /// Whether `element` is a workspace tab, group header or button of tabs the hand can carry.
    func carries(_ element: MountedElement) -> Bool {
        guard let arrangement else { return false }
        return source(of: element.id, in: arrangement.root) != nil
    }

    private func source(of id: ElementID, in node: SplitWorkspaceNode) -> SplitSource? {
        switch node {
        case .group(let group):
            if let index = group.tabs.firstIndex(of: id) { return .tab(group.tabIDs[index]) }
            // The button standing for the tabs carries the one it shows.
            if group.tabPicker == id, let selected = group.selected, group.tabIDs.indices.contains(selected) {
                return .tab(group.tabIDs[selected])
            }
            return group.header == id ? .node(group.node) : nil
        case .branch(let branch):
            return branch.children.lazy.compactMap { self.source(of: id, in: $0.content) }.first
        }
    }

    /// Takes the hand carrying a tab or group: tells the workspace each new destination, and the destination it lets
    /// go over. The layout's edit decides what each destination does.
    /// Design: docs/design/host/workspace.md#carrying-a-tab
    func carry(_ input: HeardInput, on element: MountedElement, in runtime: HostRuntime) -> Bool {
        guard case let .drag(phase, x, y, from) = input else { return false }
        guard let arrangement, let plan = surface, source(of: element.id, in: arrangement.root) != nil else {
            // A tab that left the layout under the hand carries nothing further.
            guard carrying?.mount == element.mount else { return false }
            carrying = nil
            owner?.send(SplitWorkspaceContract.dropTargetChanged.token, [.nothing], in: runtime)
            invalidate?()
            return true
        }
        func destination(_ held: Carry) -> SplitTarget? {
            SplitWorkspaceDrop.target(at: Point(x: held.from.x + x, y: held.from.y + y), in: plan, arrangement: arrangement,
                                      direction: direction)
        }
        func tell(_ event: EventKey, _ value: MemberValue) { owner?.send(event, [value], in: runtime) }
        switch phase {
        case .began:
            guard let source = source(of: element.id, in: arrangement.root), let frame = plan.places[element.id] else { return false }
            carrying = Carry(source: source, mount: element.mount, from: Point(x: frame.x + from.x, y: frame.y + from.y))
        case .changed:
            guard var held = carrying, held.mount == element.mount else { return false }
            let target = destination(held)
            guard target != held.target else { return true }
            held.target = target
            carrying = held
            tell(SplitWorkspaceContract.dropTargetChanged.token, target.map { SplitDrop(source: held.source, target: $0) }.memberValue)
        case .ended:
            guard let held = carrying, held.mount == element.mount else { return false }
            carrying = nil
            if let target = destination(held) {
                tell(SplitWorkspaceContract.dropped.token, SplitDrop(source: held.source, target: target).memberValue)
            } else {
                tell(SplitWorkspaceContract.dropTargetChanged.token, .nothing)
            }
            invalidate?()
        case .cancelled:
            guard carrying?.mount == element.mount else { return false }
            carrying = nil
            tell(SplitWorkspaceContract.dropTargetChanged.token, .nothing)
            invalidate?()
        }
        return true
    }

    /// Where the drop under way would leave the carried content: the preview's tree, its active group and its
    /// maximizations laid out by the same arithmetic.
    func previewFrame(of arrangement: SplitWorkspaceArrangement, in room: Rect,
                      measure: @escaping SplitWorkspaceArithmetic.Measure) -> Rect? {
        guard carrying != nil, let value = owner?.value(SplitWorkspaceContract.preview.token),
              let preview = SplitWorkspacePreview(memberValue: value) else { return nil }
        let candidate = SplitWorkspaceArrangement(root: preview.root,
                                                  inset: arrangement.inset, preview: arrangement.preview,
                                                  maximized: preview.maximized, active: preview.focus,
                                                  picker: arrangement.picker)
        var scratch = sizings
        SplitWorkspaceArithmetic.commit(candidate, into: &scratch)
        let laid = SplitWorkspaceArithmetic.places(of: candidate, in: room, padding: owner?.insets(.padding) ?? Insets(0),
                                                   direction: direction, sizings: &scratch, dividerThickness: thickness,
                                                   headerSpacing: headerSpacing, measure: measure)
        return laid.groups[preview.focus]
    }
}

extension SplitPresentation {
    /// The divider a carried tab would be inserted at, where the workspace takes that destination.
    var dropDivider: ElementID? {
        guard case let .between(branch, first, _)? = carrying?.target,
              owner?.value(SplitWorkspaceContract.preview.token).flatMap(SplitWorkspacePreview.init(memberValue:)) != nil,
              let index = surface?.children[branch]?.firstIndex(of: first) else { return nil }
        return surface?.dividers.first { $0.value.branch == branch && $0.value.index == index }?.key
    }
}

extension MountedElement {
    /// Whether the element is a part its workspace carries - a tab, a group's header or the button standing for its
    /// tabs: a child of a workspace that hears drags, but for a divider, which resizes. A host hears its drag as the
    /// platform's own drag and drop, the part's picture following the hand, and tells it as a press dragged: the
    /// carry above decides what it does.
    /// Design: docs/design/host/workspace.md#carrying-a-tab
    public var isCarriedByWorkspace: Bool {
        parent?.type == SplitWorkspaceContract.nodeType && type != SplitDividerContract.nodeType && hearing.contains(.drags)
    }
}
