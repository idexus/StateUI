// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// One edge of a view, where `.safeAreaInset(edge:)` stands a view. The start
/// and the end follow the direction the inset is laid out in - said after it, or
/// around it: right to left, the start is the right edge.
public enum SafeAreaEdge: Int32, Sendable {
    /// The edge a line of words starts from.
    case start = 0

    /// The top edge.
    case top = 1

    /// The edge a line of words ends at.
    case end = 2

    /// The bottom edge.
    case bottom = 3
}

extension SafeAreaEdge: HostRepresentable {}
