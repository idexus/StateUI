// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The layout a carried tab or group would leave, worked out by the same edit a drop makes, and the group that would
/// hold what was carried.
@_spi(Host) public struct SplitWorkspacePreview: Equatable, Sendable, HostRepresentable {
    /// The whole tree after the drop; a group the drop would make has no places yet.
    public let root: SplitWorkspaceNode
    /// The group the carried content would stand in.
    public let focus: SplitNodeID

    /// Creates the outcome of one drop.
    public init(root: SplitWorkspaceNode, focus: SplitNodeID) {
        self.root = root
        self.focus = focus
    }

    /// The tree, then the group.
    public var memberValue: MemberValue { .values([root.memberValue, focus.memberValue]) }

    /// Reads a tree and its focus.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 2, let root = SplitWorkspaceNode(memberValue: parts[0]),
              let focus = SplitNodeID(memberValue: parts[1]) else { return nil }
        self.init(root: root, focus: focus)
    }
}
