// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Regions of tab groups whose panels the user resizes. Every group's panel, header and content and every divider is
/// a child of this one element, placed by the layout's tree, so a tab's content keeps its parent as the tree changes.
public enum SplitWorkspaceContract: ElementContract {
    /// The node type the surface describes.
    public static let nodeType: NodeType = "SplitWorkspace"
    /// StateUI determines every panel's and divider's geometry.
    public static let layer: ElementLayer = .stateUI
    /// A surface is a layout.
    public static let tiers: [any Tier.Type] = [LayoutContract.self]
    /// The logical tree and the children that present it.
    @_spi(Host) public static let arrangement = ElementProperty<Self, SplitWorkspaceArrangement>(
        "arrangement", layer: .structure, travels: false)
    /// The user completed an adjustment of one branch.
    @_spi(Host) public static let branchResized = ElementEvent<Self, SplitBranchAdjustment>("branchResized", layer: .stateUI)
    /// The surface's own members.
    public static let members: [any ContractMember] = [arrangement, branchResized]
}
