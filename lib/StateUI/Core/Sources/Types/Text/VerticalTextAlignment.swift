// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Where a text's lines sit down the height its own box was given - what `.textAlignment(vertical:)` and
/// `Draw.text`'s `verticalAlignment` take.
public enum VerticalTextAlignment: Int32, Sendable {
    /// Against the top.
    case top = 0

    /// In the middle.
    case center = 1

    /// Against the bottom.
    case bottom = 2
}

extension VerticalTextAlignment: HostRepresentable {}
extension VerticalTextAlignment: StateChoice {}
