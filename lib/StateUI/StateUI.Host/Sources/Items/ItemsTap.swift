// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a tap on an item does where the toolkit's collection decides nothing of it: it selects the item where the
/// list selects - adding it to a selection of many or taking it away - and opens it, unless it changes a selection
/// of many; a tap past the first of its run - the second of a double-click - does neither.
/// Design: docs/design/host/items.md#a-tap
@_spi(Host) public struct ItemsTap: Equatable, Sendable {
    /// The items selected after the tap; nil where the selection stays as it was.
    public let selected: [String]?

    /// Whether the tap opens the item.
    public let opens: Bool

    /// A tap - the `count`th of its run - on the item of `identity` in a list selecting as `mode` says, `selected`
    /// selected before it.
    public init(on identity: String, mode: SelectionMode, selected: [String], count: Int) {
        guard count <= 1 else {
            self.selected = nil
            opens = false
            return
        }
        switch mode {
        case .none: self.selected = nil
        case .single: self.selected = [identity]
        case .multiple:
            self.selected = selected.contains(identity) ? selected.filter { $0 != identity } : selected + [identity]
        }
        opens = Self.opens(in: mode)
    }

    /// Whether a tap opens an item in a list selecting as `mode` says: not where it changes a selection of many.
    public static func opens(in mode: SelectionMode) -> Bool {
        mode != .multiple
    }

    /// Whether a click - the `count`th of its run - opens the item of `identity` where the toolkit selects on it
    /// itself, `selected` selected after it: the first of its run alone, in a list selecting none, or where it left
    /// the item selected in a list selecting one.
    public static func opens(_ identity: String, in mode: SelectionMode, selected: [String], count: Int) -> Bool {
        guard count <= 1, opens(in: mode) else { return false }
        return mode == .none || selected.contains(identity)
    }
}
