// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words heading the section of a menu they start - a `Text` written in a menu: nobody chooses them, and the entries
/// after them, to the next line, are theirs.
public enum MenuHeadingContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "MenuHeading"

    /// It carries structure: the menu draws its own section's heading.
    public static let layer: ElementLayer = .structure

    /// Its words.
    public static let tiers: [any Tier.Type] = [TextElementContract.self]

    /// The element's own members: none.
    public static let members: [any ContractMember] = []
}
