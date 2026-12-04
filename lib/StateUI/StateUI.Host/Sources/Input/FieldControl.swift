// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which native control stands for a field of one line - the same on every host: the platform's secure field while
/// its words are hidden, whatever its kind, and its kind's own otherwise, the plain field or the search field.
/// Design: docs/design/host/runtime.md#a-field-hiding-its-words
@_spi(Host) public enum FieldControl: Equatable, Sendable {
    /// The platform's plain field.
    case plain

    /// The platform's search field.
    case search

    /// The platform's secure field, its words hidden.
    case secure

    /// The control standing for a field of `type` whose words are `hidden`, or not.
    public static func standing(for type: NodeType, hidden: Bool) -> FieldControl {
        if hidden { return .secure }
        return type == SearchFieldContract.nodeType ? .search : .plain
    }
}
