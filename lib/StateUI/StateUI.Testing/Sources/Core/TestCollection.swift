// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An ItemsView in a window with no toolkit: cells reused as a platform's collection reuses them, each row standing at
/// what it measures, by the host layer's rule (`ItemHolders.contentSize`), or at the estimate where nothing measures it.
/// Design: docs/design/host/testing.md#a-lists-rows
@MainActor final class TestCollection {
    private final class Cell: ItemHolder {
        var identity: String?
        weak var shown: MountedElement?

        func hold(_ identity: String, _ item: MountedElement?) -> Bool {
            self.identity = identity
            guard shown !== item else { return false }
            unplaceShown()
            shown = item
            return true
        }
        func letGo() {
            unplaceShown()
            identity = nil
            shown = nil
        }

        /// The row the cell gives up stands nowhere, though the list keeps it built: no frame finds it in its place.
        private func unplaceShown() {
            (shown?.native as? ToolkitlessView)?.placed = nil
        }
    }

    let items: ItemHolders
    private var cells: [Cell] = []
    private var held: [String] = []
    private var extents: [String: Double] = [:]

    /// The rows standing at the estimate: nothing measured them, so their frames say what is missing.
    private(set) var estimated: Set<String> = []
    /// The rows a pass gave the estimate as no cell held them yet.
    private var unheld: Set<String> = []

    /// The first entry the window shows, a row's first.
    var first = 0
    /// How far that row stands above the window's start: a scroll stands an item where its alignment says, a row
    /// partly hidden before it - or, negative, the gap before the row showing.
    var lead = 0.0
    /// Where each entry the window shows stands from the window's start, as the last pass laid it.
    private var laid: [String: Rect] = [:]
    /// The entry a selection brings into view at the next pass, as a scroll to it nearest stands it.
    private var nearing: String?
    private var pending: (target: ItemsScrollTarget, anchor: String, lead: Double)?

    init(_ element: MountedElement, in runtime: HostRuntime) {
        items = ItemHolders(element, in: runtime)
    }

    /// The item enclosing a passive part of a row. A control or a tap handler takes its own press.
    static func row(at element: MountedElement) -> (list: MountedElement, items: ItemHolders, id: String)? {
        var part = element
        while let parent = part.parent {
            guard isPassive(part) else { return nil }
            if let list = (parent.native as? ToolkitlessView)?.collection {
                guard let id = list.items.identity(of: part), list.items.isItem(id) else { return nil }
                return (parent, list.items, id)
            }
            part = parent
        }
        return nil
    }

    /// Whether `part` hands a press on it to what holds it: it hears no tap, takes no click and is no control.
    static func isPassive(_ part: MountedElement) -> Bool {
        !part.hearing.contains(.taps) && part.handler(.clicked) == nil
            && WornMembers.element(part.type, wears: FocusElementContract.self) != true
    }

    /// A selection outside the viewport brings its row into the next placement.
    func bringIntoView(_ id: String) -> Bool {
        guard !items.isVisible(id), items.identities.contains(id) else { return false }
        nearing = id
        return true
    }

    /// Where each shown row stands in `room`, as the last pass laid it, and whether it stands at the estimate.
    func places(in room: Rect) -> [(item: MountedElement, place: Rect, estimated: Bool)] {
        cells.compactMap { cell in
            guard let identity = cell.identity, let item = cell.shown, let place = laid[identity] else { return nil }
            return (item, Rect(x: room.x + place.x, y: room.y + place.y, width: place.width, height: place.height),
                    estimated.contains(identity))
        }
    }

    /// Holds the rows that fill the viewport from the first shown - a program's scroll standing its item where its
    /// alignment says (`ScrollAlignment.place`) - each measured by `measure` where it is built, at the length its
    /// cell has across, a reused cell given another entry as a platform's collection gives one.
    func display(width: Double?, height: Double?, measure: (MountedElement, Double) -> Size) {
        let changed = items.takeEntries() != nil
        let identities = items.identities
        // The measures of rows gone go with them.
        if changed {
            let current = Set(identities)
            extents = extents.filter { current.contains($0.key) }
            estimated.formIntersection(current)
        }
        let target = items.scrollTarget ?? nearing.map { ItemsScrollTarget(identity: $0, alignment: .nearest) }
        if identities.isEmpty {
            pending = nil
        } else if pending?.target != target {
            pending = target.map { ($0, identities[min(first, identities.count - 1)], lead) }
        }
        let across = items.layout.isAcross
        let cross = across ? height : width
        guard !identities.isEmpty, let length = across ? width : height, length > 0,
              cross.map({ $0 > 0 }) ?? true else {
            if !held.isEmpty { (held, laid) = ([], [:]); reuseCells(for: []) }
            _ = items.childrenChanged()
            _ = items.laidOut()
            return
        }
        let rows = TestRows(
            items.entries, count: identities.count, layout: items.layout, cross: cross ?? 0)
        // A row a cell came to hold already built - one near the view before - is measured in the next pass, as a
        // toolkit lays out again what its cells now show; the passes are bounded.
        let origin = pending.map { (identities.firstIndex(of: $0.anchor) ?? first, $0.lead) } ?? (first, lead)
        let targetIndex = target.flatMap { identities.firstIndex(of: $0.identity) }
        for _ in 0..<4 {
            unheld = []
            var measured: [Int: Double] = [:]
            func entryExtent(_ index: Int) -> Double {
                if let known = measured[index] { return known }
                let found = self.extent(
                    of: identities[index], across: across, cross: rows.places[index].crossLength, measure: measure)
                measured[index] = found
                return found
            }
            func rowExtent(_ row: Int) -> Double { rows.entries(in: row).map(entryExtent).max() ?? 0 }
            // Where the rows before a scroll's item stand is read, not measured: what is known, else the estimate.
            let kept = items.contentSize(of: Cell(), across: across, width: across ? nil : width, showing: false) {
                .zero
            }
            func knownExtent(_ index: Int) -> Double {
                measured[index] ?? extents[identities[index]] ?? (across ? kept.width : kept.height)
            }
            var stood: (Int, Double)?
            if let alignment = target?.alignment, let index = targetIndex {
                (first, lead) = stand(index, alignment, rows: rows, length: length, extent: knownExtent, from: origin) { row in
                    rows.entries(in: row).map(knownExtent).max() ?? 0
                }
                stood = (first, lead)
            }
            var shown: [Int] = []
            var filled = -lead
            var row = rows.places[min(first, identities.count - 1)].row
            while row < rows.count, filled < length {
                filled += (shown.isEmpty ? 0 : rows.before[row]) + rowExtent(row)
                shown.append(row)
                row += 1
            }
            // The window stays full at the list's end: rows before the first come in, the last standing at its end.
            if filled < length {
                filled += lead
                while filled < length, let top = shown.first, top > 0 {
                    filled += rows.before[top] + rowExtent(top - 1)
                    shown.insert(top - 1, at: 0)
                }
                lead = max(0, filled - length)
            }
            if let top = shown.first { first = rows.starts[top] }
            var names: [String] = []
            var places: [String: Rect] = [:]
            var along = -lead
            for (place, row) in shown.enumerated() {
                if place > 0 { along += rows.before[row] }
                for index in rows.entries(in: row) {
                    let (cell, size) = (rows.places[index], entryExtent(index))
                    names.append(identities[index])
                    places[identities[index]] = across
                        ? Rect(x: along, y: cell.crossStart, width: size, height: cell.crossLength)
                        : Rect(x: cell.crossStart, y: along, width: cell.crossLength, height: size)
                }
                along += rowExtent(row)
            }
            laid = places
            if names != held {
                held = names
                reuseCells(for: names)
            }
            _ = items.childrenChanged()
            // What this pass measured may differ from what the target stood by: it stands again on the measures.
            var moved = false
            if let alignment = target?.alignment, let index = targetIndex, let stood {
                let measuredExtent = { (index: Int) in self.extents[identities[index]] ?? knownExtent(index) }
                let again = stand(index, alignment, rows: rows, length: length, extent: measuredExtent, from: origin) { row in
                    rows.entries(in: row).map(measuredExtent).max() ?? 0
                }
                moved = again.0 != stood.0 || abs(again.1 - stood.1) > 0.001
            }
            guard moved || unheld.contains(where: { items.holder(of: $0)?.shown != nil }) else { break }
        }
        nearing = nil
        _ = items.laidOut()
        if items.scrollTarget == nil { pending = nil }
    }

    /// The first entry of the row standing where `alignment` puts the entry at `index` along the list `length` long,
    /// and how far that row stands above the window - the row holding that place, so the entry stands whole; the first
    /// shown now where it stands already.
    private func stand(
        _ index: Int, _ alignment: ScrollAlignment, rows: TestRows, length: Double, extent: (Int) -> Double,
        from standing: (Int, Double), rowExtent: (Int) -> Double
    ) -> (Int, Double) {
        let (first, lead) = standing
        let (target, now) = (rows.places[index].row, rows.places[min(first, rows.places.count - 1)].row)
        var starts: [Double] = []
        var at = 0.0
        for row in 0...max(target, now) {
            if row > 0 { at += rows.before[row] }
            starts.append(at)
            at += rowExtent(row)
        }
        guard let place = alignment.place(of: starts[target], length: extent(index), in: length, at: starts[now] + lead)
        else { return (first, lead) }
        // The first row shown reaches into the window: a place in the gap after a row stands the next one first.
        let offset = max(0, place)
        let row = min(starts.indices.first { starts[$0] + rowExtent($0) > offset + 0.001 } ?? target, target)
        return (rows.starts[row], offset - starts[row])
    }

    /// The cells still showing a row keep it; the others are given the rows come into view, and the rest end showing.
    private func reuseCells(for names: [String]) {
        let shown = Set(names)
        var kept: [String: Cell] = [:]
        var spare: [Cell] = []
        for cell in cells {
            if let identity = cell.identity, shown.contains(identity), kept[identity] == nil {
                kept[identity] = cell
            } else {
                spare.append(cell)
            }
        }
        var given: [(identity: String, holder: any ItemHolder)] = []
        cells = names.map { name in
            if let cell = kept[name] { return cell }
            let cell = spare.isEmpty ? Cell() : spare.removeFirst()
            given.append((name, cell))
            return cell
        }
        items.hold(given, endingShowing: spare)
    }

    /// The room a row takes along the list: what it measures where it is built, else the room the items last took,
    /// the estimate before any - and such a row is said to stand at the estimate.
    private func extent(of identity: String, across: Bool, cross: Double, measure: (MountedElement, Double) -> Size) -> Double {
        let holder: any ItemHolder = cells.first { $0.identity == identity } ?? Cell()
        let item = items.item(identity)
        let showing = item != nil && holder.identity == identity
        let size = items.contentSize(of: holder, across: across, width: across ? nil : cross, showing: showing) {
            item.map { measure($0, cross) } ?? .zero
        }
        var along = across ? size.width : size.height
        if showing, along > 0 {
            estimated.remove(identity)
        } else {
            if !showing { unheld.insert(identity) }
            if along <= 0 {
                let kept = items.contentSize(of: holder, across: across, width: across ? nil : cross, showing: false) { .zero }
                along = across ? kept.width : kept.height
            }
            estimated.insert(identity)
        }
        extents[identity] = along
        return along
    }
}
