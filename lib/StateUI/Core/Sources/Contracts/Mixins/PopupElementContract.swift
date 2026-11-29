// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a control whose choices open over the page holds and reports - a picker, a date's and a time's: whether they
/// show, and their opening and closing.
public enum PopupElementContract: Tier {
    /// The tier's own name.
    public static let name = "PopupElement"

    /// Whether its choices are showing.
    public static let isOpen = ElementProperty<Self, Bool>("isOpen", layer: .native)

    /// Its choices have opened.
    public static let opened = ElementEvent<Self, Void>("opened", layer: .native)

    /// Its choices have closed - by a choice, a tap outside, or the platform.
    public static let closed = ElementEvent<Self, Void>("closed", layer: .native)

    /// The tier's own members.
    public static let members: [any ContractMember] = [isOpen, opened, closed]
}
