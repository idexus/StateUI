// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a group's header shows its tabs in the room its menu leaves: every tab where all fit; else one button of
/// them, at its own width where that fits - a platform's button narrowed breaks its words; else none - the panel's
/// menu lists them.
/// Design: docs/design/host/workspace.md#a-headers-tabs
@_spi(Host) public enum SplitTabStrip {
    /// What stands for a group's tabs in its header.
    public enum Form: Equatable {
        /// Every tab, in order.
        case tabs
        /// The button of the tabs, at its own width.
        case button
        /// Nothing: the `…` lists the tabs.
        case menu
    }

    /// What stands for tabs `widths` wide with `spacing` between neighbors in `room`, where their button is `button`
    /// wide.
    public static func form(_ widths: [Double], button: Double, room: Double, spacing: Double) -> Form {
        let every = widths.reduce(0, +) + Double(max(0, widths.count - 1)) * spacing
        if every <= room { return .tabs }
        if button > 0, button <= room { return .button }
        return .menu
    }
}
