// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension ItemsLayout {
    /// Whether the items run across - a row, which scrolls sideways and whose items ask for their width.
    @_spi(Host) public var isAcross: Bool {
        if case .row = self { return true }
        return false
    }

    /// What a list clear of `clearance` keeps at its ends, which its items scroll under, and at its sides, between which they
    /// are laid.
    /// Design: docs/design/host/items.md#between-the-sides
    @_spi(Host) public func parts(of clearance: Clearance) -> (ends: Clearance, sides: Clearance) {
        let down = Clearance(top: clearance.top, left: 0, bottom: clearance.bottom, right: 0)
        let across = Clearance(top: 0, left: clearance.left, bottom: 0, right: clearance.right)
        return isAcross ? (across, down) : (down, across)
    }
}
