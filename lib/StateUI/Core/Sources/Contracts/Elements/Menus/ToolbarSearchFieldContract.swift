// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The search on a bar - what a `SearchField` written in `.toolbar { }` or a `Toolbar` is - standing on the bar it is
/// written on, as its platform stands a bar's search.
public enum ToolbarSearchFieldContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ToolbarSearchField"

    /// Every base host presents it as its platform presents a bar's search, keeping its text's state.
    public static let layer: ElementLayer = .adaptive

    /// The bar's search is its text, its placeholder, its being enabled and submitted, and the name automation finds
    /// it by.
    public static let tiers: [any Tier.Type] = [
        AutomationElementContract.self, EnabledElementContract.self, TextElementContract.self,
        PlaceholderElementContract.self, SubmitElementContract.self,
    ]

    /// When it stands as its magnifier alone.
    public static let collapses = ElementProperty<Self, SearchCollapse>(
        "collapses", layer: .adaptive, travels: false, cleared: false, unsaid: .automatic)

    /// The element's own members.
    public static let members: [any ContractMember] = [collapses]
}
