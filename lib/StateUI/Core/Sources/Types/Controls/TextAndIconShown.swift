// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Which of an element's words and picture show - a button's, a bar's item's. Words out of sight still name it to
/// assistive technology; an element with no picture shows its words whatever this says.
///
///     Button {
///         delete()
///     } label: {
///         Label("Delete", icon: "trash.png")
///     }
///     .shows(.iconOnly)
public enum TextAndIconShown: Int32, Sendable, CaseIterable {
    /// As the place it stands shows them: a button among views its words beside its picture, a bar's item its
    /// picture alone.
    case automatic = 0

    /// Its words beside its picture.
    case textAndIcon = 1

    /// Its words alone.
    case textOnly = 2

    /// Its picture alone.
    case iconOnly = 3
}

extension TextAndIconShown: HostRepresentable {}

extension TextAndIconShown: StateChoice {}
