// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The space between the letters of words an element draws as written - a text, a button's caption, a run.
public enum LetterSpacingElementContract: Tier {
    /// The tier's name.
    public static let name = "LetterSpacingElement"

    /// The space between the letters.
    public static let letterSpacing = ElementProperty<Self, Double>(
        "letterSpacing", layer: .native, moves: .text)

    /// The tier's own members.
    public static let members: [any ContractMember] = [letterSpacing]
}
