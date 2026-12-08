// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where an element's picture stands beside its words, and how large: the side, the gap and the square it stands in.
public enum IconPlacementElementContract: Tier {
    /// The tier's name.
    public static let name = "IconPlacementElement"

    /// Which side of the words the picture stands on.
    public static let iconSide = ElementProperty<Self, IconSide>("iconSide", layer: .adaptive)

    /// The gap between the picture and the words, in device units.
    public static let iconSpacing = ElementProperty<Self, Double>("iconSpacing", layer: .adaptive)

    /// The side of the square the picture stands in, in points: a platform's glyph drawn to fit it, a picture fitted
    /// in it as its content mode says; the platform's own size unless set.
    public static let iconSize = ElementProperty<Self, Double>("iconSize", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [iconSide, iconSpacing, iconSize]
}
