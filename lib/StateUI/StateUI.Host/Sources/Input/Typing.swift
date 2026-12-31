// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the field holding the keyboard does with the keys pressed, as its toolkit tells it: no field holds the
/// keyboard, the user types words into one, or an input method composes words in it - whose keys are all the
/// method's, a key held with the platform's own key or Alt excepted.
/// Design: docs/design/types/keyboard.md#a-key-typed
@_spi(Host) public enum Typing: Sendable, Equatable {
    /// No field holds the keyboard.
    case none
    /// The user types words into the field holding the keyboard.
    case words
    /// An input method composes words in the field holding the keyboard: its keys are the method's.
    case composing
}
