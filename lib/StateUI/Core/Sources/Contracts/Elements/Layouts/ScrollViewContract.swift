// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A scrollable container.
public enum ScrollViewContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ScrollView"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// A scroller is a view, padded around what it holds, pulled to refresh it.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, PaddingElementContract.self, BorderElementContract.self, FocusElementContract.self,
        RefreshElementContract.self, SafeAreaElementContract.self,
    ]

    /// Whether the bar along the bottom is drawn.
    public static let horizontalScrollIndicator = ElementProperty<Self, ScrollIndicatorVisibility>(
        "horizontalScrollIndicator", layer: .adaptive)

    /// Which ways it scrolls; down where it says none.
    public static let orientations = ElementProperty<Self, Orientations>("orientations", layer: .native)

    /// Where the scroller stands, in device units from the content's top-left
    /// corner: one point, so a diagonal scroll arrives on both orientations together.
    public static let scrollOffset = ElementProperty<Self, Point>(
        "scrollOffset", layer: .structure, travels: false)

    /// The scroller came to rest.
    public static let scrollStopped = ElementEvent<Self, Void>("scrollStopped", layer: .native)

    /// Whether the bar down the side is drawn.
    public static let verticalScrollIndicator = ElementProperty<Self, ScrollIndicatorVisibility>(
        "verticalScrollIndicator", layer: .adaptive)

    /// The element's own members.
    public static let members: [any ContractMember] = [
        orientations, horizontalScrollIndicator, scrollOffset, scrollStopped, verticalScrollIndicator,
    ]
}
