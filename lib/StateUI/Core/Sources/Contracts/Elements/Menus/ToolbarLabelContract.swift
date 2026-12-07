// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words on the page's bar that nobody chooses - how many items, what was last saved.
public enum ToolbarLabelContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ToolbarLabel"

    /// It carries structure, not a platform control of its own.
    public static let layer: ElementLayer = .structure

    /// The tiers it wears: its picture and words, the name automation finds it by, and the look a bar's item wears.
    public static let tiers: [any Tier.Type] = [
        IconElementContract.self, TextElementContract.self, AutomationElementContract.self, TextColorElementContract.self,
        FontElementContract.self, BackgroundElementContract.self, BorderElementContract.self, PaddingElementContract.self,
        StyledElementContract.self,
    ]

    /// The element's own members.
    public static let members: [any ContractMember] = []
}
