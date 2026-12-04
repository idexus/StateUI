// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a text field is for, which decides the control the platform shows it as.
///
///     TextField($query)
///         .kind(.search)
public enum TextFieldKind: Sendable, CaseIterable {
    /// An ordinary field for a line of words.
    case plain

    /// A field for what to search for: the platform's search field, which draws the magnifier and the button that
    /// empties it, and whose return key searches.
    case search
}

extension TextFieldKind {
    /// The contract of the element a field of this kind is: what its node is made through, and what a host
    /// realizes it by.
    /// Design: docs/design/views/controls.md#a-text-fields-kind
    @_spi(Host) public var contract: any ElementContract.Type {
        switch self {
        case .plain: TextFieldContract.self
        case .search: SearchFieldContract.self
        }
    }
}
