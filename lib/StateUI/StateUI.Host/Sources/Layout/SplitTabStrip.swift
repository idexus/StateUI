// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which tabs of a group's header stand in the room its tools and menu leave. The tabs keep their order; the selected
/// tab always stands, taking the place of the last tabs that fit before it, and the menu names every tab.
@_spi(Host) public enum SplitTabStrip {
    /// Whether each tab of `widths` stands in `room`, with `spacing` between neighbors.
    public static func fit(_ widths: [Double], selected: Int?, room: Double, spacing: Double) -> [Bool] {
        var shown = Array(repeating: false, count: widths.count)
        func used() -> Double {
            let standing = widths.indices.filter { shown[$0] }
            return standing.reduce(0) { $0 + widths[$1] } + Double(max(0, standing.count - 1)) * spacing
        }
        for index in widths.indices {
            shown[index] = true
            if used() > room {
                shown[index] = false
                break
            }
        }
        guard let selected, widths.indices.contains(selected), !shown[selected] else { return shown }
        shown[selected] = true
        while used() > room, let last = widths.indices.last(where: { shown[$0] && $0 != selected }) { shown[last] = false }
        return shown
    }
}
