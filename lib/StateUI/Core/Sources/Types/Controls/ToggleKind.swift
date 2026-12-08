// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// The form a `Toggle` takes: the platform's own for an on/off setting, a switch, a box that is ticked, or a button
/// that stays pressed while it is on.
///
///     Toggle("Wi-Fi", isOn: $wifi)
///         .kind(.switch)
public enum ToggleKind: Int32, Sendable, CaseIterable {
    /// The form the platform gives an on/off setting where nothing else is said - a switch on a phone, a box that is
    /// ticked where a desktop's forms use one, and a button among a toolbar's tools, a workspace panel's header too.
    case automatic = 0

    /// A switch that slides on and off.
    case `switch` = 1

    /// A box that is ticked or not - the form a form's list of choices uses.
    case checkbox = 2

    /// A button that stays pressed while it is on - the form a toolbar gives a setting.
    case button = 3
}

extension ToggleKind: HostRepresentable {}
