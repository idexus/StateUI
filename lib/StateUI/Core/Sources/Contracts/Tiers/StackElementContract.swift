// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Placement along a stack's axis and across its wrapped lines.
public enum StackElementContract: Tier {
    /// The tier's name.
    public static let name = "StackElement"

    /// A stack is a layout.
    public static let tiers: [any Tier.Type] = [LayoutElementContract.self]

    /// The space between adjacent children, also used between lines unless overridden.
    public static let spacing = ElementProperty<Self, Double>("spacing", layer: .native, moves: .spacing)

    /// Whether children continue on another line when the offered length runs out.
    public static let wraps = ElementProperty<Self, Bool>("wraps", layer: .stateUI)

    /// The gap between wrapped lines when supplied explicitly.
    public static let lineSpacing = ElementProperty<Self, Double>("lineSpacing", layer: .stateUI, moves: .spacing)

    /// The alignment of each wrapped line along the stack's axis.
    public static let lineAlignment = ElementProperty<Self, TextAlignment>("lineAlignment", layer: .stateUI)

    /// The tier's own members.
    public static let members: [any ContractMember] = [lineAlignment, lineSpacing, spacing, wraps]
}
