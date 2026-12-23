// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One value selected out of a list.
public enum PickerContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "Picker"

    /// Every base host presents it with its native control.
    public static let layer: ElementLayer = .native

    /// A picker is a view of text in a font, aligned and tinted.
    public static let tiers: [any Tier.Type] = [
        ViewContract.self, TextColorElementContract.self, FontElementContract.self,
        TextAlignmentElementContract.self, TintElementContract.self, FocusElementContract.self,
        PopupElementContract.self,
        PlaceholderElementContract.self, ChoiceElementContract.self, TextAndIconElementContract.self,
    ]

    /// How the values are offered: a menu, segments, radio buttons or a bar of
    /// tabs. Another value makes the picker anew - each is another control.
    public static let kind = ElementProperty<Self, PickerKind>(
        "kind", layer: .native, remakes: true)

    /// The side of its words each option's picture stands on, in the options' order; none where the platform puts every
    /// one where its control does.
    public static let iconSides = ElementProperty<Self, [IconSide]>("iconSides", layer: .adaptive)

    /// The element's own members.
    public static let members: [any ContractMember] = [iconSides, kind]
}
