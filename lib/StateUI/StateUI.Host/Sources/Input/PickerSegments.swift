// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How segments stand where a platform has no segmented control and makes them of radio buttons: in a row while their
/// own widths fit the room the picker is given, one above another where they would not.
/// Design: docs/design/views/controls.md#a-pickers-kind
@_spi(Host) public enum PickerSegments {
    /// Whether segments `widths` wide stand in a row in `room` - the width the picker is given, nil where nothing
    /// bounds it - with `spacing` between each two: a row no wider than the room.
    public static func standInARow(_ widths: [Double], spacing: Double = 0, room: Double?) -> Bool {
        guard let room else { return true }
        let row = widths.reduce(0, +) + spacing * Double(max(widths.count - 1, 0))
        return row <= room
    }
}
