// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Differ {
    /// Names a workspace surface's places by the elements its children became, once they are reconciled; nothing
    /// for an element with no arrangement. A step of its own, so the walk's recursive frame reads nothing of the node.
    /// Design: docs/design/host/workspace.md#one-element-many-places
    @inline(never)
    func describeWorkspace(_ work: ElementWork, children: [RenderedNode]) {
        guard let arrange = work.node.split?.arrangement else { return }
        var elements: [SplitPlace: ElementID] = [:]
        for child in children {
            if let place = child.identity?.value.base as? SplitPlace { elements[place] = child.id }
        }
        let (arrangement, preview) = arrange { elements[$0] }
        describeLate(SplitWorkspaceContract.arrangement.token, arrangement.memberValue, in: work)
        describeLate(SplitWorkspaceContract.preview.token, preview?.memberValue, in: work)
    }

    // A value written after the children: the property comparison before them read it as gone.
    private func describeLate(_ member: PropertyKey, _ value: MemberValue?, in work: ElementWork) {
        let old = work.previous?.properties[member]
        work.patch.clearedProperties.removeAll { $0 == member }
        work.node.properties[member] = value
        if let value {
            work.patch.properties[member] = value == old && !work.patch.fresh ? nil : value
        } else {
            work.patch.properties[member] = nil
            if old != nil { work.patch.clearedProperties.append(member); work.patch.clearedProperties.sort() }
        }
    }
}
