// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One row of a picker's group in a menu: the place of the option it shows, and the version of the options it was
/// shown from, so a row held from before they moved chooses nothing.
/// Design: docs/design/host/pages.md#a-picker-in-a-menu
@_spi(Host) public struct MenuOption: Equatable, Sendable {
    /// The place of the option the row shows.
    public let index: Int

    /// The version of the options the row was shown from.
    public let version: Int

    /// The row showing the option at `index` of the options of `version`.
    public init(index: Int, version: Int) {
        self.index = index
        self.version = version
    }
}
