// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where the keyboard's focus stands among a workspace's groups.
/// Design: docs/design/host/workspace.md#the-group-worked-in
extension SplitPresentation {
    /// The focus moved, `holds` saying whether it stands in an element's view: where it came into the content of a
    /// group other than the one it stood in - its tab's, or what an empty group shows - and that group is not the
    /// active one, the workspace hears it at once.
    public func focusMoved(holds: (MountedElement) -> Bool?) {
        guard let owner, owner.lifecycle == .active, let arrangement, let tree = owner.tree else { return }
        let places = Dictionary(owner.children.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        func holder(_ node: SplitWorkspaceNode) -> SplitNodeID? {
            switch node {
            case .group(let group):
                return group.content.flatMap { places[$0] }.flatMap(holds) == true ? group.node : nil
            case .branch(let branch):
                for child in branch.children { if let group = holder(child.content) { return group } }
                return nil
            }
        }
        let group = holder(arrangement.root)
        // Only a change counts: the same holder told again undoes no choice the user or the program made since.
        guard group != focusGroup else { return }
        focusGroup = group
        guard let group, group != arrangement.active,
              let handler = owner.handler(SplitWorkspaceContract.focusEntered.token) else { return }
        tree.raise(handler, [group.memberValue])
    }
}
