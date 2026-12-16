// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Where a view sits across the width its layout gives it - what `.alignment(horizontal:)` takes. Its start and its
/// end follow the writing direction.
public enum HorizontalAlignment: Int32, Sendable {
    /// At the edge where a line of words starts, taking only the room it needs.
    case start = 0

    /// In the middle, taking only the room it needs.
    case center = 1

    /// At the edge where a line of words ends, taking only the room it needs.
    case end = 2

    /// Taking all of it. The default.
    case fill = 3
}

extension HorizontalAlignment: HostRepresentable {}
extension HorizontalAlignment: StateChoice {}
