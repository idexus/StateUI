// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a `Button`'s menu opens beside its action: by an arrow of its own, or by a long press. A button whose click
/// only opens a menu is a `Menu`.
///
///     Button("Save") { save() }
///         .menu(.longPress) { Button("Save as…") { saveAs() } }
public enum ButtonMenuOpening: Sendable, CaseIterable {
    /// The button splits, as `.split`.
    case automatic

    /// The button splits: its click its own, an arrow of its own opening the menu.
    case split

    /// The click is the button's own and no arrow shows: a long press on the button opens the menu, as the platform
    /// makes one - a press and hold, or a right click.
    case longPress
}
