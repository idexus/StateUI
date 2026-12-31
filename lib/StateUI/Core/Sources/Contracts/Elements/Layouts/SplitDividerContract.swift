// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The adjustable boundary between two adjacent panels. A split creates each divider and supplies its keyboard,
/// pointer and accessibility behavior. The split's `.divider` builder supplies the passive drawing inside it.
public enum SplitDividerContract: ElementContract {
    /// The node type the divider describes.
    public static let nodeType: NodeType = "SplitDivider"
    /// Each platform presents the divider and its input using its own toolkit.
    public static let layer: ElementLayer = .adaptive
    /// A divider takes keyboard focus and hears the keys that adjust its neighbors.
    public static let tiers: [any Tier.Type] = [FocusElementContract.self, KeyboardElementContract.self]
    /// The panel immediately before this divider in logical order.
    @_spi(Host) public static let after = ElementProperty<Self, ElementID>("after", layer: .structure, travels: false)
    /// The divider entered a different presentation state.
    public static let contextChanged = ElementEvent<Self, SplitDividerContext>("contextChanged", layer: .stateUI)
    /// The divider's own members.
    public static let members: [any ContractMember] = [after, contextChanged]
}
