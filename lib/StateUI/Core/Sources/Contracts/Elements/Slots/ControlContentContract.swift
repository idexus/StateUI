// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The views a control stands in place of its words and picture.
public enum ControlContentContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ControlContent"

    /// It carries structure, not a platform control of its own: its control stands the view it holds.
    public static let layer: ElementLayer = .structure

    /// The element's own members.
    public static let members: [any ContractMember] = []
}
