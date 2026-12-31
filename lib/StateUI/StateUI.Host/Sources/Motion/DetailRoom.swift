// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The width a sidebar view's detail rests at once its sidebar stands shown or folded away, the same on every host
/// that lays the detail out where a slide will rest before the slide: the room as it stands now, less what the
/// sidebar's column took of it as it last stood so - never the detail's own width remembered, which a window resized
/// while the sidebar was folded leaves behind.
/// Design: docs/design/host/motion.md#a-sidebar-sliding
@_spi(Host) public struct DetailRoom: Sendable {
    /// What the sidebar's column took of the room, shown and folded, as each last stood.
    private var taken: [Bool: Double] = [:]

    /// Nothing stood yet.
    public init() {}

    /// Notes that the detail stood `detail` wide in a room `room` wide, the sidebar `shown` or folded away.
    public mutating func stood(_ detail: Double, in room: Double, shown: Bool) {
        taken[shown] = room - detail
    }

    /// The width the detail rests at in a room `room` wide once the sidebar stands `shown`: the room less what the
    /// column took as it last stood so, else less `column` - the host's own reckoning, before it ever stood so.
    public func width(in room: Double, shown: Bool, column: Double) -> Double {
        room - (taken[shown] ?? column)
    }
}
