// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Differ {
    /// Names a workspace surface's places by the elements its children became, once they are reconciled.
    /// Design: docs/design/host/workspace.md#one-element-many-places
    func describeWorkspace(_ work: ElementWork, children: [RenderedNode],
                         _ arrange: @MainActor ((SplitPlace) -> ElementID?) -> SplitWorkspaceArrangement) {
        var elements: [SplitPlace: ElementID] = [:]
        for child in children {
            if let place = child.identity?.value.base as? SplitPlace { elements[place] = child.id }
        }
        let member = SplitWorkspaceContract.arrangement.token
        let value = arrange { elements[$0] }.memberValue
        let old = work.previous?.properties[member]
        // The arrangement is written after the children, so the property comparison before them read it as gone.
        work.patch.clearedProperties.removeAll { $0 == member }
        work.node.properties[member] = value
        work.patch.properties[member] = value == old && !work.patch.fresh ? nil : value
    }
}
