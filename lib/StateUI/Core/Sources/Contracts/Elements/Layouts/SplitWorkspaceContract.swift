// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Regions of tab groups whose panels the user resizes. Every group's panel, header and content and every divider is
/// a child of this one element, placed by the layout's tree, so a tab's content keeps its parent as the tree changes.
public enum SplitWorkspaceContract: ElementContract {
    /// The node type the surface describes.
    public static let nodeType: NodeType = "SplitWorkspace"
    /// StateUI determines every panel's and divider's geometry.
    public static let layer: ElementLayer = .stateUI
    /// A surface is a layout whose dividers take their room.
    public static let tiers: [any Tier.Type] = [LayoutContract.self, DividedElementContract.self]
    /// The logical thickness of a divider when the author gives none.
    @_spi(Host) public static let defaultDividerThickness = 8.0
    /// The logical tree and the children that present it.
    @_spi(Host) public static let arrangement = ElementProperty<Self, SplitWorkspaceArrangement>(
        "arrangement", layer: .structure, travels: false)
    /// The layout a carried tab or group would leave where the hand stands now.
    @_spi(Host) public static let preview = ElementProperty<Self, SplitWorkspacePreview>(
        "preview", layer: .structure, travels: false)
    /// The hand carrying a tab or group came over another destination, or over none.
    @_spi(Host) public static let dropTargetChanged = ElementEvent<Self, SplitDrop?>("dropTargetChanged", layer: .stateUI)
    /// The hand let go of a carried tab or group over a destination.
    @_spi(Host) public static let dropped = ElementEvent<Self, SplitDrop>("dropped", layer: .stateUI)
    /// The focus came into the content of a group other than the one it stood in, so the user works in that group.
    @_spi(Host) public static let focusEntered = ElementEvent<Self, SplitNodeID>("focusEntered", layer: .stateUI)
    /// The room between each panel's header and its content, in logical units: nought unless set.
    public static let headerSpacing = ElementProperty<Self, Double>("headerSpacing", layer: .stateUI, moves: .spacing)
    /// The workspace's room turned wider than tall or taller than wide, so the layout's other arrangement fits it.
    @_spi(Host) public static let variantChanged = ElementEvent<Self, SplitVariant>("variantChanged", layer: .stateUI)
    /// The user completed an adjustment of one branch.
    @_spi(Host) public static let branchResized = ElementEvent<Self, SplitBranchAdjustment>("branchResized", layer: .stateUI)
    /// The surface's own members.
    public static let members: [any ContractMember] = [arrangement, branchResized, dropTargetChanged, dropped, focusEntered, headerSpacing, preview, variantChanged]
}
