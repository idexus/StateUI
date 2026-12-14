// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What is asked before its window closes: a page, and an arrangement standing where a page stands, that answers
/// whether the window it stands in may close - asked by its user's request and by a program's `close()` alike,
/// once for every request made while it answers.
public enum WindowCloseElementContract: Tier {
    /// The tier's name.
    public static let name = "WindowCloseElement"

    /// The window this page or arrangement stands in is asked to close, and waits for its answer.
    public static let windowCloseRequested = ElementEvent<Self, Void>("windowCloseRequested", layer: .structure)

    /// The tier's own members.
    public static let members: [any ContractMember] = [windowCloseRequested]
}
