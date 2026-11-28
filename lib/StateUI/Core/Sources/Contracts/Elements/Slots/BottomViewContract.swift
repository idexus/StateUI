// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The view a page stands at its foot, its safe area ending above it.
public enum BottomViewContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "BottomView"

    /// Each host stands it as its platform's bars stand: over the page where they stand over it, else beside it.
    public static let layer: ElementLayer = .adaptive

    /// How what scrolls under the view shows at its edge.
    public static let scrollEdge = ElementProperty<Self, ScrollEdgeTreatment>("scrollEdge", layer: .adaptive)

    /// The element's own members.
    public static let members: [any ContractMember] = [scrollEdge]
}
