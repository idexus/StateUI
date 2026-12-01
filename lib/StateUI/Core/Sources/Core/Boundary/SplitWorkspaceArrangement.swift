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
    /// The group the user works in, which a room too narrow for every panel shows alone; nil for none yet.
    public let active: SplitNodeID?
    /// The child choosing the group a narrow room shows; nil where the workspace has none.
    public let picker: ElementID?

    /// Creates the arrangement of one workspace.
    public init(root: SplitWorkspaceNode, dividerThickness: Double, inset: Double, preview: ElementID,
                maximized: [SplitWorkspaceMaximized] = [], variant: SplitVariant? = nil, active: SplitNodeID? = nil,
                picker: ElementID? = nil) {
        self.root = root
        self.dividerThickness = dividerThickness
        self.inset = inset
        self.preview = preview
        self.maximized = maximized
        self.variant = variant
        self.active = active
        self.picker = picker
    }

    /// The tree, the divider thickness, the panel inset, the preview's place, the maximizations, the variant, the
    /// active group and the picker's place.
    public var memberValue: MemberValue {
        .values([root.memberValue, .number(dividerThickness), .number(inset), preview.memberValue, maximized.memberValue,
                 variant?.memberValue ?? .nothing, active?.memberValue ?? .nothing, picker?.memberValue ?? .nothing])
    }

    /// Reads a complete arrangement with finite, nonnegative lengths.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 8, let root = SplitWorkspaceNode(memberValue: parts[0]),
              case .number(let thickness) = parts[1], thickness.isFinite && thickness >= 0,
              case .number(let inset) = parts[2], inset.isFinite && inset >= 0,
              let preview = ElementID(memberValue: parts[3]),
              let maximized = [SplitWorkspaceMaximized](memberValue: parts[4]) else { return nil }
        var variant: SplitVariant?
        if parts[5] != .nothing {
            guard let shown = SplitVariant(memberValue: parts[5]) else { return nil }
            variant = shown
        }
        var active: SplitNodeID?, picker: ElementID?
        if parts[6] != .nothing {
            guard let group = SplitNodeID(memberValue: parts[6]) else { return nil }
            active = group
        }
        if parts[7] != .nothing {
            guard let place = ElementID(memberValue: parts[7]) else { return nil }
            picker = place
        }
        self.init(root: root, dividerThickness: thickness, inset: inset, preview: preview, maximized: maximized, variant: variant,
                  active: active, picker: picker)
    }
}
