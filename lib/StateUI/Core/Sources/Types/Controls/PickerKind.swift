// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// How a picker offers its values: a field opening a list, a row of segments,
/// a radio button for each, or the platform's bar of tabs.
///
///     Picker(Span.allCases, selection: $span) { "\($0)" }
///         .kind(.segmented)
public enum PickerKind: Int32, Sendable, CaseIterable {
    /// A field showing the selected value, opening the list of all - the
    /// platform's own pop-up or drop-down.
    case menu = 0

    /// A row of segments, one for each value, the selected one marked - for a
    /// few short values.
    case segmented = 1

    /// A radio button for each value, the selected one on - every value in
    /// sight.
    case radio = 2

    /// The platform's bar of tabs, one for each value, its picture and its
    /// words - the bar a `TabView` shows, choosing a value and standing where
    /// the picker is written. For the few places an application is made of.
    case tabBar = 3
}

extension PickerKind: HostRepresentable {}
