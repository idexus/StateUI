// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The logical tree a workspace surface lays its places out by: the region arrangement, each region's groups,
/// and the surface children standing in for each group and divider.
/// Design: docs/design/host/workspace.md#one-element-many-places
@_spi(Host) public struct SplitWorkspaceArrangement: Equatable, Sendable, HostRepresentable {
    /// The outermost slot's content.
    public let root: SplitWorkspaceNode
    /// The room each divider takes between neighboring panels.
    public let dividerThickness: Double
    /// The room between a group's frame and its header and content.
    public let inset: Double

    /// Creates the arrangement of one surface.
    public init(root: SplitWorkspaceNode, dividerThickness: Double, inset: Double) {
        self.root = root
        self.dividerThickness = dividerThickness
        self.inset = inset
    }

    /// The tree, the divider thickness and the panel inset.
    public var memberValue: MemberValue { .values([root.memberValue, .number(dividerThickness), .number(inset)]) }

    /// Reads a complete arrangement with finite, nonnegative lengths.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 3, let root = SplitWorkspaceNode(memberValue: parts[0]),
              case .number(let thickness) = parts[1], thickness.isFinite && thickness >= 0,
              case .number(let inset) = parts[2], inset.isFinite && inset >= 0 else { return nil }
        self.init(root: root, dividerThickness: thickness, inset: inset)
    }
}
