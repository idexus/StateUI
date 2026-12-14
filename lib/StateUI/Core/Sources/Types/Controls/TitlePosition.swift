// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Where a page's title stands on its bar.
///
///     NotesPage().pageTitle("Notes").pageTitlePosition(.start)
public enum TitlePosition: Int32, Sendable, CaseIterable {
    /// Where the platform stands a page's title: at the bar's start on a desktop and on Android, in its middle on
    /// iOS and on the Web.
    case automatic = 0

    /// At the edge a line of words starts from, right after the way back and the sidebar's toggle, the actions
    /// at the other edge.
    case start = 1
}

extension TitlePosition: HostRepresentable {}

extension TitlePosition: StateChoice {}
