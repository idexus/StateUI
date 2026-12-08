// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A row of a picker's group in a menu, held as its menu showed it: choosing it later does what the user's choosing
/// that row does then, whatever the menu has become.
@_spi(Host) @MainActor public struct HeldRow {
    private let chosen: @MainActor () throws -> Void

    /// The row whose choosing `chosen` does, through the native row's own target.
    public init(_ chosen: @escaping @MainActor () throws -> Void) {
        self.chosen = chosen
    }

    /// Chooses the row, as the user's choosing it does.
    public func choose() throws {
        try chosen()
    }
}
