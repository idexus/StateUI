// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Room on a bar: the bar's own flexible space, sharing the bar's free room as the bar shares it, or given a width,
/// the bar's fixed space of that width.
public enum ToolbarSpacerContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ToolbarSpacer"

    /// It carries structure, not a platform control of its own: the bar keeps its own room.
    public static let layer: ElementLayer = .structure

    /// The width of a fixed space; unsaid, the space is flexible.
    public static let width = ElementProperty<Self, Double>("width", layer: .adaptive, travels: false)

    /// The element's own members.
    public static let members: [any ContractMember] = [width]
}
