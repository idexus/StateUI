// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Lays its children one over another, each in the whole room or in the area it names.
public enum ZStackContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "ZStack"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// It is a layout; the area each child stands in is the child's own.
    public static let tiers: [any Tier.Type] = [LayoutElementContract.self, PaddingElementContract.self]

    /// The number of the private drag area this surface takes values from.
    public static let localDropScope = ElementProperty<Self, Int>("localDropScope", layer: .structure, travels: false)

    /// A drag of the area's own value changed, in surface coordinates and its resolved reading direction.
    public static let localDropUpdated = ElementEvent<Self, (GesturePhase, Point, LayoutDirection)>(
        "localDropUpdated", layer: .native)

    /// Whether what the surface proposes refuses the value at the point it is dragged to now: a host shows its native
    /// refusal there. Absent, the surface takes it.
    public static let localDropRefused = ElementProperty<Self, Bool>("localDropRefused", layer: .native, travels: false)

    /// The element's own members.
    public static let members: [any ContractMember] = [localDropScope, localDropUpdated, localDropRefused]
}
