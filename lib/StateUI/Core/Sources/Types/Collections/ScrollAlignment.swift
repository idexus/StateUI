// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A closed vocabulary, numbered by StateUI: append a case, never insert one.
// Design: docs/design/types/vocabularies.md#written-out-and-appended

/// Where an item scrolled to stands in the view.
public enum ScrollAlignment: Int32, Sendable {
    /// At the start: the top of a list, the leading edge of a row.
    case start = 0

    /// In the middle.
    case center = 1

    /// At the end.
    case end = 2

    /// Wherever it moves least to be wholly in view - nowhere, where it is.
    case nearest = 3
}

extension ScrollAlignment: HostRepresentable {}

extension ScrollAlignment {
    /// Where a scroller over `room`, standing at `now`, stands for an item from `start`, `length` long, to stand
    /// where the alignment says; nil where the alignment is nearest and the item stands wholly in view already. The
    /// scroller keeps the place within its reach.
    /// Design: docs/design/host/items.md#scrolling-to-an-item
    @_spi(Host) public func place(of start: Double, length: Double, in room: Double, at now: Double) -> Double? {
        switch self {
        case .start: return start
        case .center: return start + length / 2 - room / 2
        case .end: return start + length - room
        case .nearest:
            if start >= now, start + length <= now + room { return nil }
            return start < now ? start : start + length - room
        }
    }
}
