// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A bar standing in content, wherever its author puts it: it holds what a page's bar holds - groups, each of
/// items - and shows them as the bar at a page's foot does.
public enum ToolbarContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Toolbar"

    /// Every base host stands it as its platform's own bar.
    public static let layer: ElementLayer = .adaptive

    /// A toolbar is a view wearing a bar's look.
    public static let tiers: [any Tier.Type] = [ViewContract.self, BarElementContract.self]

    /// The element's own members.
    public static let members: [any ContractMember] = []
}
