// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an arrangement of pages says of its bar's edge: how what scrolls under the bar shows there.
public enum BarScrollEdgeElementContract: Tier {
    /// The tier's name.
    public static let name = "BarScrollEdgeElement"

    /// How what scrolls under the bar shows at its edge.
    public static let barScrollEdge = ElementProperty<Self, ScrollEdgeTreatment>("barScrollEdge", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [barScrollEdge]
}
