// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a field of one line holds beside its words, a text field and a search field alike: the button that empties
/// it.
public enum TextFieldElementContract: Tier {
    /// The tier's own name.
    public static let name = "TextFieldElement"

    /// Whether the field shows the native button that empties it.
    public static let showsClearButton = ElementProperty<Self, Bool>("showsClearButton", layer: .adaptive)

    /// The tier's own members.
    public static let members: [any ContractMember] = [showsClearButton]
}
