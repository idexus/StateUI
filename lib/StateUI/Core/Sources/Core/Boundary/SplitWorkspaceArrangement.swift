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
    /// The child marking where a carried tab or group would go.
    public let preview: ElementID
    /// The groups and branches filling their scopes, in the order they were asked for.
    public let maximized: [SplitWorkspaceMaximized]
    /// The arrangement shown, for a layout with two; nil for a layout with one.
    public let variant: SplitVariant?

    /// Creates the arrangement of one workspace.
    public init(root: SplitWorkspaceNode, dividerThickness: Double, inset: Double, preview: ElementID,
                maximized: [SplitWorkspaceMaximized] = [], variant: SplitVariant? = nil) {
        self.root = root
        self.dividerThickness = dividerThickness
        self.inset = inset
        self.preview = preview
        self.maximized = maximized
        self.variant = variant
    }

    /// The tree, the divider thickness, the panel inset, the preview's place, the maximizations and the variant.
    public var memberValue: MemberValue {
        .values([root.memberValue, .number(dividerThickness), .number(inset), preview.memberValue, maximized.memberValue,
                 variant?.memberValue ?? .nothing])
    }

    /// Reads a complete arrangement with finite, nonnegative lengths.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 6, let root = SplitWorkspaceNode(memberValue: parts[0]),
              case .number(let thickness) = parts[1], thickness.isFinite && thickness >= 0,
              case .number(let inset) = parts[2], inset.isFinite && inset >= 0,
              let preview = ElementID(memberValue: parts[3]),
              let maximized = [SplitWorkspaceMaximized](memberValue: parts[4]) else { return nil }
        var variant: SplitVariant?
        if parts[5] != .nothing {
            guard let shown = SplitVariant(memberValue: parts[5]) else { return nil }
            variant = shown
        }
        self.init(root: root, dividerThickness: thickness, inset: inset, preview: preview, maximized: maximized, variant: variant)
    }
}
