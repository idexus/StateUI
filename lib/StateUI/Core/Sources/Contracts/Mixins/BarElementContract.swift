// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Sets the appearance of the bars on the visible pages of a navigation stack, tab view or sidebar.
public enum BarElementContract: Tier {
    /// The tier's name.
    public static let name = "BarElement"

    /// What the bar is made of - a color, a gradient, a blur or glass; unwritten, the platform's own material.
    public static let barBackground = ElementProperty<Self, Material>("barBackground", layer: .adaptive)

    /// The color of what stands on the bar: the title and the native
    /// affordances.
    public static let barForegroundColor = ElementProperty<Self, Color>("barForegroundColor", layer: .adaptive)

    /// How the bar's items stand, where the host draws them itself.
    public static let barItemLook = ElementProperty<Self, BarItemLook>("barItemLook", layer: .adaptive)

    /// The room between the bar's groups and its own buttons, where the host draws the bar itself.
    public static let barGroupSpacing = ElementProperty<Self, Double>("barGroupSpacing", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [
        barBackground, barForegroundColor, barItemLook, barGroupSpacing,
    ]
}
