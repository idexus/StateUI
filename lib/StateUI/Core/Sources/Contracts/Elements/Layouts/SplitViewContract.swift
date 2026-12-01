// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A row or column whose dividers let the user distribute room between neighboring panels.
public enum SplitViewContract: ElementContract {
    /// The node type the split describes.
    public static let nodeType: NodeType = "SplitView"
    /// StateUI determines panel and divider geometry.
    public static let layer: ElementLayer = .stateUI
    /// A split view is a layout.
    public static let tiers: [any Tier.Type] = [LayoutContract.self]
    /// The logical thickness of a divider when the author gives none.
    @_spi(Host) public static let defaultDividerThickness = 6.0
    /// The axis along which the panels are arranged.
    public static let orientation = ElementProperty<Self, Orientation>("orientation", layer: .stateUI)
    /// The room between adjacent panels in logical units.
    public static let dividerThickness = ElementProperty<Self, Double>("dividerThickness", layer: .stateUI, moves: .spacing)
    /// The committed sizing for each axis of this split.
    @_spi(Host) public static let adjustments = ElementProperty<Self, [SplitAdjustment]>("adjustments", layer: .structure, travels: false)
    /// The user completed an adjustment along one axis.
    @_spi(Host) public static let resized = ElementEvent<Self, SplitViewAdjustment>("resized", layer: .stateUI)
    /// The split's own members.
    public static let members: [any ContractMember] = [adjustments, dividerThickness, orientation, resized]
}
