// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Where a view sits across the height its layout gives it - what `.alignment(vertical:)` takes.
public enum VerticalAlignment: Int32, Sendable {
    /// At the top, taking only the room it needs.
    case top = 0

    /// In the middle, taking only the room it needs.
    case center = 1

    /// At the bottom, taking only the room it needs.
    case bottom = 2

    /// Taking all of it. The default.
    case fill = 3

    /// In a row, standing so its first line of words rests on the line the others aligned so rest on - a label and
    /// a value of other sizes reading as one line; a view with no words rests its foot there. Anywhere else at the
    /// top, as `.top`.
    case firstBaseline = 4
}

extension VerticalAlignment: HostRepresentable {}
extension VerticalAlignment: StateChoice {}
