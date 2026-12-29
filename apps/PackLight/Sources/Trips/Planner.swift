// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// Every window owns its packing session. Only the two display preferences survive a relaunch.
@MainActor final class Planner {
    enum Editor: Equatable {
        case item(Int?)
        case trip, rename
        case limit
    }

    private struct Snapshot {
        let trips: [Trip]
        let selection: Int
    }

    @State private(set) var trips = Trip.examples
    @State private(set) var selection = 1
    @State private var previous: Snapshot?
    @State var order = ItemOrder.manual
    @State var search = ""
    @State var searching = false
    @State private(set) var reservedHeight = 0.0
    enum Section { case items }
    var sections: FrameSet<Section>?
    @State var editor: Editor?
    @State var draft = ItemDraft()
    @State var showingTrips = false
    @State var overlays = false
    @State var notice: String?
    @State var offset = Point.zero
    var displayedOffset = Point.zero
    var viewport: Rect? {
        didSet {
            guard let height = viewport?.height, height > 0 else { return }
            if searching { reservedHeight = height }
            else if reservedHeight == 0 { restingHeight = height }
        }
    }
    private var restingHeight = 0.0
    private var revealPending = false
    @State(persistentKey: PersistentKey<Int>("packlight.limit.grams")) private var savedLimit = 5000
    @State(persistentKey: PersistentKey<Bool>("packlight.pounds")) var pounds = false

    private var nextID = (Trip.examples.flatMap { $0.items.map(\.id) }.max() ?? 0) + 1
    let drag = LocalDrag<Int>()

    var limit: Int { (1...99999).contains(savedLimit) ? savedLimit : 5000 }
    var trip: Trip { trips.first { $0.id == selection } ?? trips[0] }
    var canUndo: Bool { previous != nil && editor == nil }
    var canMove: Bool { order == .manual && search.isEmpty && editor == nil }

    var visible: [Item] {
        let term = search.lowercased()
        let rows = trip.items.filter {
            editor == .item($0.id) || term.isEmpty || $0.name.lowercased().contains(term)
                || $0.note.lowercased().contains(term) || $0.category.rawValue.lowercased().contains(term)
        }
        switch order {
        case .manual: return rows
        case .weight: return rows.sorted { $0.mass > $1.mass }
        case .name: return rows.sorted { $0.name.lowercased() < $1.name.lowercased() }
        }
    }

    func choose(_ id: Int) {
        guard trips.contains(where: { $0.id == id }) else { return }
        offset = .zero
        searching = false
        reservedHeight = 0
        selection = id
        notice = nil
        editor = nil
        search = ""
        order = .manual
        if overlays { showingTrips = false }
    }

    func begin(_ mode: Editor) {
        guard editor == nil else { return }
        if mode == .item(nil) && trip.items.count >= PackingFile.maximumItems {
            notice = "This trip already has 500 items."
            return
        }
        notice = nil
        var form = ItemDraft()
        switch mode {
        case .item(let id?):
            guard let item = trip.items.first(where: { $0.id == id }) else { return }
            form = ItemDraft(name: item.name, grams: String(item.grams), note: item.note, category: item.category)
        case .rename: form.name = trip.name
        case .limit: form.grams = String(limit)
        case .item(nil), .trip: break
        }
        searching = false
        reservedHeight = 0
        revealPending = true
        draft = form
        editor = mode
        if overlays { showingTrips = false }
    }

    var canSave: Bool {
        switch editor {
        case .item: PackingFile.valid(draft.title) && draft.weight != nil && draft.detail.utf8.count <= 512
        case .trip, .rename: PackingFile.valid(draft.title)
        case .limit: draft.weight != nil
        case nil: false
        }
    }

    func save() {
        guard canSave, let mode = editor else { return }
        let name = draft.title
        switch mode {
        case .limit:
            if let value = draft.weight { savedLimit = value }
        case .rename:
            guard let index = trips.firstIndex(where: { $0.id == selection }) else { return }
            remember()
            trips[index].name = name
        case .trip:
            addTrip(name: name, items: [])
        case .item(let id):
            guard let grams = draft.weight else { return }
            let category = draft.category
            if let id {
                update(id) {
                    $0.name = name
                    $0.note = draft.detail
                    $0.grams = grams
                    $0.category = category
                }
            } else {
                let item = Item(id: allocate(), name: name, category: category, grams: grams, quantity: 1, packed: false, note: draft.detail)
                change { $0.append(item) }
            }
            search = ""
        }
        editor = nil
    }

    func followSearch() async throws {
        guard editor == nil else { return }
        let target: Point
        if searching {
            guard let items = sections?.scrollOffset(for: .items, alignment: .start, inset: 10) else { return }
            target = items
            reservedHeight = viewport?.height ?? 0
        } else {
            target = .zero
            // Restore the full scroll range before the keyboard leaves, until the return animation ends.
            if reservedHeight > 0 { reservedHeight = max(restingHeight, reservedHeight) }
        }
        if let channel = $offset.motionChannel {
            // A keyboard resize can clamp the scroller before the binding hears it.
            // Resume only for that pending position, leaving a new gesture in control.
            let pending = !searching && displayedOffset.y < offset.y ? displayedOffset : nil
            let law = MotionLaw.eased(.milliseconds(300), curve: .cubicOut)
            let result = try await channel.move(to: target, law).result()
            try Task.checkCancellation()
            if result == .superseded, let pending, offset == pending {
                _ = try await channel.move(to: target, law).result()
                try Task.checkCancellation()
            }
        } else {
            offset = target
        }
        if !searching { reservedHeight = 0 }
    }

    func reveal(_ frame: Rect) {
        guard revealPending, let viewport, frame.height > 0 else { return }
        revealPending = false
        let delta = frame.y - viewport.y - 12
        if delta < 0 || frame.y + frame.height > viewport.y + viewport.height * 0.6 {
            offset = Point(x: 0, y: max(0, offset.y + delta))
        }
    }

    func duplicateTrip() {
        addTrip(name: String(trip.name.prefix(60)) + " (copy)", items: trip.items)
    }

    func load(_ bytes: [UInt8]) {
        guard editor == nil else {
            notice = "Finish editing before opening a list."
            return
        }
        guard let file = PackingFile(bytes: bytes) else {
            notice = "Choose a PackLight text list up to 1 MB with at most 500 items."
            return
        }
        addTrip(name: file.name, items: file.items)
        notice = "Opened \(file.name) as a new trip."
    }

    private func addTrip(name: String, items: [Item]) {
        remember()
        let id = allocate()
        let copies = items.map { item in
            var copy = item
            copy.id = allocate()
            return copy
        }
        trips.append(Trip(id: id, name: name, items: copies))
        choose(id)
    }

    func removeTrip(_ id: Int) {
        guard trips.count > 1, selection == id, editor == nil else { return }
        remember()
        trips.removeAll { $0.id == id }
        choose(trips[0].id)
    }

    func remove(_ id: Int) {
        change { $0.removeAll { $0.id == id } }
        editor = nil
    }

    func update(_ id: Int, _ action: (inout Item) -> Void) {
        change { items in
            guard let index = items.firstIndex(where: { $0.id == id }) else { return }
            action(&items[index])
        }
    }

    func move(_ source: Int, to destination: Int) {
        guard canMove else { return }
        change { items in
            guard let from = items.firstIndex(where: { $0.id == source }),
                  let to = items.firstIndex(where: { $0.id == destination }) else { return }
            items.insert(items.remove(at: from), at: to)
        }
    }

    func undo() {
        guard let snapshot = previous, canUndo else { return }
        trips = snapshot.trips
        if selection != snapshot.selection { choose(snapshot.selection) }
        previous = nil
    }

    private func allocate() -> Int {
        defer { nextID += 1 }
        return nextID
    }

    private func remember() {
        previous = Snapshot(trips: trips, selection: selection)
    }

    private func change(_ edit: (inout [Item]) -> Void) {
        guard let index = trips.firstIndex(where: { $0.id == selection }) else { return }
        var items = trips[index].items
        edit(&items)
        guard items != trips[index].items else { return }
        remember()
        trips[index].items = items
    }
}
