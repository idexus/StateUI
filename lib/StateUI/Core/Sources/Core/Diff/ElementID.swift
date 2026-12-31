// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/identity-and-diffing.md#keys

/// An element's key, stable for as long as the element lives.
///
/// `.named` keeps a literal string name, including structural names StateUI
/// assigns; `.numbered` numbers every other element. Both survive while the element
/// matches by its authored value, builder path or position. The representation
/// does not decide how an element matches, and the two namespaces never collide.
@_spi(Host) public enum ElementID: Hashable, Sendable {
    /// Assigned by the differ, from a counter, never reused. Written as a
    /// number.
    case numbered(Int)

    /// A literal name, written as text in its own namespace.
    case named(String)

    /// Whether this key carries a literal name rather than a number.
    @_spi(Host) public var isNamed: Bool {
        if case .named = self { return true }

        return false
    }
}
