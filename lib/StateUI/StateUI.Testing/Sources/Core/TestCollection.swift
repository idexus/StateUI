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

        func hold(_ identity: String, _ item: MountedElement?) {
            self.identity = identity
            shown = item
        }
        func letGo() { identity = nil; shown = nil }
    }

    let items: ItemHolders
    private var cells: [Cell] = []
    private var visible: [String] = []
    private var extents: [String: Double] = [:]

    /// The rows standing at the estimate: nothing measured them, so their frames say what is missing.
    private(set) var estimated: Set<String> = []
    /// The rows a pass gave the estimate as no cell held them yet.
    private var unheld: Set<String> = []

    var first = 0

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

    /// A selection beyond the current cells brings its row into the next placement.
    func bringIntoView(_ id: String) -> Bool {
        guard !visible.contains(id), let index = items.identities.firstIndex(of: id) else { return false }
        first = index
        return true
    }

    /// Where each shown row stands in `room`, one after another along the list, and whether it stands at the estimate.
    func places(in room: Rect) -> [(item: MountedElement, place: Rect, estimated: Bool)] {
        let across = items.layout.isAcross
        var shift = 0.0
        return cells.compactMap { cell in
            guard let identity = cell.identity else { return nil }
            let extent = extents[identity] ?? ItemHolders.estimatedExtent(across: across)
            defer { shift += extent }
            guard let item = cell.shown else { return nil }
            let place = Rect(x: room.x + (across ? shift : 0), y: room.y + (across ? 0 : shift),
                             width: across ? extent : room.width, height: across ? room.height : extent)
            return (item, place, estimated.contains(identity))
        }
    }

    /// Holds the rows that fill `size` from the first shown, each measured by `measure` where it is built - a reused
    /// cell given another entry, as a platform's collection gives one.
    func display(in size: Size, measure: (MountedElement) -> Size) {
        _ = items.takeEntries()
        let across = items.layout.isAcross
        let length = across ? size.width : size.height
        let cross = across ? size.height : size.width
        let identities = items.identities
        if let target = items.scrollTarget, let index = identities.firstIndex(of: target.identity) {
            first = index
        }
        first = min(first, max(0, identities.count - 1))
        // A row a cell came to hold already built - one near the view before - is measured in the next pass, as a
        // toolkit lays out again what its cells now show; the passes are bounded.
        for _ in 0..<4 {
            unheld = []
            var names: [String] = []
            var filled = 0.0
            var index = first
            while index < identities.count, filled < length {
                names.append(identities[index])
                filled += extent(of: identities[index], across: across, cross: cross, measure: measure)
                index += 1
            }
            // The window stays full at the list's end: rows before the first come in.
            while filled < length, first > 0 {
                first -= 1
                names.insert(identities[first], at: 0)
                filled += extent(of: identities[first], across: across, cross: cross, measure: measure)
            }
            if names != visible {
                visible = names
                reuseCells(for: names)
            }
            _ = items.childrenChanged()
            guard unheld.contains(where: { items.holder(of: $0)?.shown != nil }) else { break }
        }
        _ = items.laidOut()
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
    private func extent(of identity: String, across: Bool, cross: Double, measure: (MountedElement) -> Size) -> Double {
        let holder: any ItemHolder = cells.first { $0.identity == identity } ?? Cell()
        let item = items.item(identity)
        let showing = item != nil && holder.identity == identity
        let size = items.contentSize(of: holder, across: across, width: across ? nil : cross, showing: showing) {
            item.map(measure) ?? .zero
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
