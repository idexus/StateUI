// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What every field a user types into has: the text's limits and caret, the
/// keyboard it asks for, and the placeholder shown while it is empty.
public enum TextInputContract: Tier {
    /// The tier's name.
    public static let name = "TextInput"

    /// A field is a view.
    public static let tiers: [any Tier.Type] = [ViewContract.self, FocusElementContract.self, PlaceholderElementContract.self]

    /// Where the caret is, in characters from the start.
    public static let cursorPosition = ElementProperty<Self, Int>(
        "cursorPosition", layer: .native, travels: false)

    /// What the text is for, which picks the on-screen keyboard.
    public static let inputPurpose = ElementProperty<Self, InputPurpose>("inputPurpose", layer: .adaptive)

    /// Whether the text can be selected and copied but not changed.
    public static let isReadOnly = ElementProperty<Self, Bool>("isReadOnly", layer: .native)

    /// Whether the platform's spellcheck marks the text.
    public static let isSpellCheckEnabled = ElementProperty<Self, Bool>("isSpellCheckEnabled", layer: .native)

    /// Whether the platform suggests the next word.
    public static let isTextPredictionEnabled = ElementProperty<Self, Bool>(
        "isTextPredictionEnabled", layer: .native)

    /// The most characters the field holds.
    public static let maximumLength = ElementProperty<Self, Int>(
        "maximumLength", layer: .native, travels: false)

    /// The placeholder's color.
    public static let placeholderColor = ElementProperty<Self, Color>("placeholderColor", layer: .native)

    /// The part of the text that is selected: where it starts and how many characters it holds, the caret alone
    /// where it holds none.
    public static let selection = ElementProperty<Self, TextSelection>(
        "selection", layer: .native, travels: false)

    /// The user moved the selection, with the one the field holds.
    public static let selectionChanged = ElementEvent<Self, TextSelection>("selectionChanged", layer: .native)

    /// How many characters are selected from the caret.
    public static let selectionLength = ElementProperty<Self, Int>(
        "selectionLength", layer: .native, travels: false)

    /// The user changed the text, with the text the field holds.
    public static let textChanged = ElementEvent<Self, String>("textChanged", layer: .native)

    /// The tier's own members.
    public static let members: [any ContractMember] = [cursorPosition, inputPurpose, isReadOnly, isSpellCheckEnabled, isTextPredictionEnabled, maximumLength, placeholderColor, selection, selectionChanged, selectionLength, textChanged]
}
