// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a key pressed on a list holding the keyboard does: Return opens the selected item of a list selecting one;
/// down and up move a selection of one in a list to the next and the previous item. Any other key, mode or layout is
/// left to whoever takes the key next.
/// Design: docs/design/host/items.md#a-key
@_spi(Host) public struct ItemsKey: Equatable, Sendable {
    /// The items selected after the key; nil where the selection stays as it was.
    public let selected: [String]?

    /// The item the key opens; nil where it opens none.
    public let opens: String?

    /// `key` pressed on a list of `items`, in the order they show, laid out as `layout` says and selecting as
    /// `mode` says, `selected` selected.
    public init(_ key: Key, items: [String], layout: ItemsLayout, mode: SelectionMode, selected: [String]) {
        let current = selected.first.flatMap(items.firstIndex(of:))
        var moved: [String]?
        var opened: String?
        if mode == .single {
            switch key {
            case .return:
                opened = current.map { items[$0] }
            case .downArrow, .upArrow:
                guard case .list = layout, !items.isEmpty else { break }
                let down = key == .downArrow
                let next = current.map { $0 + (down ? 1 : -1) } ?? (down ? 0 : items.count - 1)
                if items.indices.contains(next) { moved = [items[next]] }
            default: break
            }
        }
        self.selected = moved
        opens = opened
    }

    /// Whether the list takes the key: it selects or opens something.
    public var isTaken: Bool { selected != nil || opens != nil }
}
