// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Reports specific keys pressed while the element has keyboard focus.
/// A text field can use the arrow keys to select a suggestion.
public enum KeyboardElementContract: Tier {
    /// The tier's name.
    public static let name = "KeyboardElement"

    /// A key listed in `keysTaken` and the modifiers held when the user pressed it.
    public static let keyPressed = ElementEvent<Self, (Key, KeyModifiers)>("keyPressed", layer: .native)

    /// The keys the element takes as they are pressed, in StateUI's order.
    public static let keysTaken = ElementProperty<Self, [Key]>("keysTaken", layer: .structure, travels: false)

    /// The tier's own members.
    public static let members: [any ContractMember] = [keyPressed, keysTaken]
}
