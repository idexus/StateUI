// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A field the user types into, which hears the keys it takes while it holds the keyboard.
public enum KeyboardElementContract: Tier {
    /// The tier's name.
    public static let name = "KeyboardElement"

    /// A key the field takes (`keysTaken`) was pressed while it held the keyboard - with the keys held with it.
    public static let keyPressed = ElementEvent<Self, (Key, KeyModifiers)>("keyPressed", layer: .native)

    /// The keys the element takes as they are pressed, in StateUI's order.
    public static let keysTaken = ElementProperty<Self, [Key]>("keysTaken", layer: .structure, travels: false)

    /// The tier's own members.
    public static let members: [any ContractMember] = [keyPressed, keysTaken]
}
