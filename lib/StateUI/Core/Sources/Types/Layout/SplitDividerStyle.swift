// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// A standard look of the dividers between panels. Each turns the accent under the pointer, while the user drags it
/// and where a carried tab would land.
///
///     SplitView(.horizontal) {
///         Text("Source")
///         Text("Preview")
///     }
///     .dividerStyle(.dots)
public enum SplitDividerStyle: Int32, Sendable, CaseIterable {
    /// The platform's own line, always shown, drawn in the accent while lit.
    case line = 0

    /// A short capsule across the divider's middle, shown on every divider while the pointer moves over the element.
    case capsule = 1

    /// Three small dots across the divider's middle, shown on every divider while the pointer moves over the element.
    case dots = 2
}

extension SplitDividerStyle: HostRepresentable {}

extension SplitDividerStyle: StateChoice {}
