// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What divides its room into panels the user resizes: the room each divider takes between neighboring panels.
public enum DividedElementContract: Tier {
    /// The tier's name.
    public static let name = "DividedElement"

    /// The room each divider takes between neighboring panels, in logical units; the element's own default unless set.
    public static let dividerThickness = ElementProperty<Self, Double>("dividerThickness", layer: .stateUI, moves: .spacing)

    /// The tier's own members.
    public static let members: [any ContractMember] = [dividerThickness]
}
