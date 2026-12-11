// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// The form a button takes: the platform's button, or its link - words drawn as the platform draws a link, met as
/// one by assistive technology. A `Button` is the platform's button and a `Link` its link: each writes its own,
/// and a button opening a menu is the platform's menu button.
public enum ButtonKind: Int32, Sendable, CaseIterable {
    /// The platform's button - what a `Button` is.
    case button = 0

    /// The platform's link: its words in the platform's link color, reached by the keyboard and pressed as a button
    /// is - what a `Link` is.
    case link = 1
}

extension ButtonKind: HostRepresentable {}
