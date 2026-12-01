// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The layout a carried tab or group would leave, worked out by the same edit a drop makes, and the group that would
/// hold what was carried.
@_spi(Host) public struct SplitWorkspacePreview: Equatable, Sendable, HostRepresentable {
    /// The whole tree after the drop; a group the drop would make has no places yet.
    public let root: SplitWorkspaceNode
    /// The group the carried content would stand in, the active one after the drop.
    public let focus: SplitNodeID
    /// The maximizations standing after the drop.
    public let maximized: [SplitWorkspaceMaximized]

    /// Creates the outcome of one drop.
    public init(root: SplitWorkspaceNode, focus: SplitNodeID, maximized: [SplitWorkspaceMaximized] = []) {
        self.root = root
        self.focus = focus
        self.maximized = maximized
    }

    /// The tree, the group, then the maximizations.
    public var memberValue: MemberValue { .values([root.memberValue, focus.memberValue, maximized.memberValue]) }

    /// Reads a tree, its focus and its maximizations.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 3, let root = SplitWorkspaceNode(memberValue: parts[0]),
              let focus = SplitNodeID(memberValue: parts[1]),
              let maximized = [SplitWorkspaceMaximized](memberValue: parts[2]) else { return nil }
        self.init(root: root, focus: focus, maximized: maximized)
    }
}
