// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Differ {
    /// Keeps committed sizing for this life of the split; its own read makes only the split a reader.
    func prepareSplit(_ work: ElementWork) {
        let same = work.rendered.map { $0.type == .splitView && Self.sameKinds($0.views, work.views) } ?? false
        let sizes = (same ? work.rendered?.splitSizes : nil) ?? SplitSizeRecord()
        work.splitSizes = sizes
        sizes.listen(on: &work.node)
        if work.expanded == nil { work.expanded = work.madeByViews }
    }

    /// A divider follows its panel in focus and reading order. Window and toolbar slots have no dividers.
    func insertSplitDividers(
        in split: Node, children: inout [RenderedNode], patches: inout [HostPatch], sizes: SplitSizeRecord,
        matching: ChildMatching, under parent: ElementID
    ) {
        let panels = children.filter { !NodeType.slotTypes.contains($0.type) }
        let axis = split.properties[SplitViewContract.orientation.token].flatMap(Orientation.init(memberValue:)) ?? .horizontal
        sizes.reconcile(panels, orientation: axis)
        guard panels.count > 1 else { return }

        let thickness = DividedElementContract.thickness(
            written: split.properties[DividedElementContract.dividerThickness.token]?.number, of: split.type,
            style: split.properties[DividedElementContract.dividerStyle.token])
        let direction: Orientation = axis == .horizontal ? .vertical : .horizontal
        var orderedChildren: [RenderedNode] = []
        var orderedPatches: [HostPatch] = []
        orderedChildren.reserveCapacity(children.count + panels.count - 1)
        orderedPatches.reserveCapacity(children.count + panels.count - 1)
        for (child, patch) in zip(children, patches) {
            orderedChildren.append(child)
            orderedPatches.append(patch)
            guard child.id != panels.last?.id && !NodeType.slotTypes.contains(child.type) else { continue }
            let view = SplitDivider(after: child.id, direction: direction, thickness: thickness,
                                    drivenThickness: split.driven[.dividerThickness], appearance: dividerDrawing(of: split))
            var divider = view.node
            divider.identify(SplitBoundary(after: child.id))
            let next = identified(divider, at: 0, by: matching, under: parent)
            describesPagePlacer = nil
            let (handle, update) = element(id: next.id, rendered: next.match, node: next.node)
            orderedChildren.append(handle)
            orderedPatches.append(update)
        }
        children = orderedChildren
        patches = orderedPatches
    }
}

extension Differ {
    /// A workspace's dividers after its places, given as a split view's are: the room its own value or its style
    /// gives them - its kind's and look's default where neither does - and the state driving it, so a thickness moves
    /// no place but the dividers.
    /// Design: docs/design/host/workspace.md#measuring-the-tree
    func appendWorkspaceDividers(
        _ dividers: [(place: SplitPlace, direction: Orientation)], of workspace: Node, children: inout [RenderedNode],
        patches: inout [HostPatch], matching: ChildMatching, under parent: ElementID
    ) {
        let thickness = DividedElementContract.thickness(
            written: workspace.properties[DividedElementContract.dividerThickness.token]?.number, of: workspace.type,
            style: workspace.properties[DividedElementContract.dividerStyle.token])
        for (place, direction) in dividers {
            var divider = SplitDivider(after: nil, direction: direction, thickness: thickness,
                                       drivenThickness: workspace.driven[.dividerThickness],
                                       appearance: dividerDrawing(of: workspace)).node
            divider.identify(place)
            let next = identified(divider, at: 0, by: matching, under: parent)
            describesPagePlacer = nil
            let (handle, update) = element(id: next.id, rendered: next.match, node: next.node)
            children.append(handle)
            patches.append(update)
        }
    }
}

extension Differ {
    /// What draws inside an element's dividers: its own drawing, else its standard look, else nothing - the
    /// platform's line.
    func dividerDrawing(of element: Node) -> (@MainActor (SplitDividerContext) -> [Node])? {
        if let own = element.split?.dividerDrawing { return own }
        guard let style = element.properties[DividedElementContract.dividerStyle.token].flatMap(SplitDividerStyle.init(memberValue:))
        else { return nil }
        return { style.drawing($0) }
    }
}

private struct SplitBoundary: Hashable {
    let after: ElementID
}
