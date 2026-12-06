// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A control's one accent color.
public enum TintElementContract: Tier {
    /// The tier's name.
    public static let name = "TintElement"

    /// The color the control's own marks are drawn in - a switch's track, a
    /// slider's filled part, a spinner, the icon of the platform's an image
    /// shows; a picture of the application's keeps its own colors.
    public static let tint = ElementProperty<Self, Color>("tint", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [tint]
}
