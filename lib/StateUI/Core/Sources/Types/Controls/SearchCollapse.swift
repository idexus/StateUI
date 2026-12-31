// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// When a bar's search stands as its magnifier alone, which opens the field across the bar - what
/// `SearchField.collapses(_:)` takes.
public enum SearchCollapse: Int32, Sendable {
    /// As the platform's bars do: a field while the bar has room for one, else the magnifier.
    case automatic = 0

    /// Always, however wide the bar.
    case always = 1
}

extension SearchCollapse: HostRepresentable {}
