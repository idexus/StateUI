// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an arrangement declares of the bar at its pages' foot apart from the one at their top: `BarElementContract` is
/// the top's, and a word said of both bars stands in each.
public enum BottomBarElementContract: Tier {
    /// The tier's name.
    public static let name = "BottomBarElement"

    /// How the items of the bar at a page's foot stand, where the host draws them itself.
    public static let bottomBarItemLook = ElementProperty<Self, BarItemLook>("bottomBarItemLook", layer: .adaptive)

    /// The room between the groups of the bar at a page's foot, where the host draws the bar itself.
    public static let bottomBarGroupSpacing = ElementProperty<Self, Double>("bottomBarGroupSpacing", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [bottomBarItemLook, bottomBarGroupSpacing]
}
