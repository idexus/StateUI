// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Keeps modifiers on a composed view or `ViewScope` active when its content switches branches.
/// For example, a sheet attached to the scope stays open when an edit replaces the button underneath.
/// The anchor itself draws nothing.
public enum AnchorContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Anchor"

    /// It carries structure: the view it holds stands in its place.
    public static let layer: ElementLayer = .structure

    /// The element's own members.
    public static let members: [any ContractMember] = []
}
