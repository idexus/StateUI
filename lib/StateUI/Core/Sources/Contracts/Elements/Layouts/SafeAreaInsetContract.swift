// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A view standing along an edge of the view it modifies, which stands clear of it in the rest of its safe area: the
/// content first, then the layer holding the view. On an arrangement it holds the layer alone, the arrangement's own.
public enum SafeAreaInsetContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "SafeAreaInset"

    /// Each host stands the view where its platform lets a view stand along that edge: on a page within its bars;
    /// around an arrangement outside its pages and bars where the platform permits, else at the nearest place that
    /// keeps it the arrangement's own, in its order - and where none does, it is left out and said.
    public static let layer: ElementLayer = .adaptive

    /// Around a view it is the view its parent places, with what a view's modifier writes after it; around an
    /// arrangement it is the arrangement's own and takes none of them.
    public static let tiers: [any Tier.Type] = [ViewContract.self]

    /// The edge the view stands along.
    public static let edge = ElementProperty<Self, SafeAreaEdge>("edge", layer: .stateUI, travels: false)

    /// How far what it leaves stands from it - less than nothing overlaps it; absent, the platform's own spacing.
    public static let spacing = ElementProperty<Self, Double>("spacing", layer: .adaptive, travels: false)

    /// The element's own members.
    public static let members: [any ContractMember] = [edge, spacing]
}
