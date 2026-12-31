// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One row of a picker's group in a menu: the place of the option it shows, and the number of that option's value, which a
/// choice is made by - a menu stays open as it was opened, its options moving under it.
/// Design: docs/design/host/pages.md#a-picker-in-a-menu
@_spi(Host) public struct MenuOption: Equatable, Sendable {
    /// The place of the option the row shows.
    public let index: Int

    /// The number of the value the row was shown for (`ChoiceElementContract.optionNumbers`).
    public let number: Int

    /// The row showing the option at `index`, whose value has `number`.
    public init(index: Int, number: Int) {
        self.index = index
        self.number = number
    }
}
