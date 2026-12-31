import StateUI

extension WindowKind where Value == String {
    static let studioNotes = WindowKind("studio.notes")
}

/// A resource link carries document keys in panel order and its selected position.
struct StudioAddress: Equatable {
    let items: [DeskItem]
    let selected: Int

    init?(_ items: [DeskItem], selected: Int) {
        guard !items.isEmpty, items.allSatisfy(\.isDocument), items.indices.contains(selected),
              items.count <= 100 else { return nil }
        self.items = items
        self.selected = selected
    }

    var path: String { "\(selected)/" + items.map(\.token).joined(separator: ",") }
    var url: String {
        #if WEB
        "#open/" + path
        #else
        "stateui-studio://open/" + path
        #endif
    }

    init?(reading address: String) {
        let path: Substring
        if let fragment = address.lastIndex(of: "#"), address[fragment...].hasPrefix("#open/") {
            path = address[fragment...].dropFirst(6)
        } else if address.hasPrefix("stateui-studio://open/") {
            path = address.dropFirst("stateui-studio://open/".count)
        } else { return nil }
        guard path.utf8.count <= 2048 else { return nil }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let selected = Int(parts[0]), String(selected) == parts[0] else { return nil }
        let tokens = parts[1].split(separator: ",", omittingEmptySubsequences: false)
        let items = tokens.compactMap { DeskItem(token: String($0)) }
        guard items.count == tokens.count else { return nil }
        self.init(items, selected: selected)
    }

    init?(source: DeskSource, layout: DeskLayout) {
        guard let ticket = layout.closeTicket(source), let node = layout.current.nodes[ticket.group] else { return nil }
        let selected = node.selected.flatMap(ticket.ids.firstIndex) ?? 0
        self.init(ticket.ids.compactMap { layout.openings[$0] }, selected: selected)
    }

    func newDesk() -> DeskLayout {
        let tabs = items.indices.map { OpeningID(number: $0 + 1) }
        let node = DeskNode(id: 1, region: .editors, content: .group(tabs, selected: tabs[selected]))
        let tree = DeskArrangement(root: 1, nodes: [1: node], active: 1)
        return DeskLayout(openings: Dictionary(uniqueKeysWithValues: zip(tabs, items)),
                          arrangements: [.landscape: tree, .portrait: tree], lastOpening: tabs.count, lastNode: 1)
    }

    func show(in layout: inout DeskLayout) {
        guard let group = layout.current.groups.first(where: { $0.region == .editors }) else { return }
        var shown: [OpeningID] = []
        for item in items {
            let existing = layout.openingIDs.first { !shown.contains($0) && layout.openings[$0] == item }
            if let existing, let current = layout.current.group(of: existing) {
                if current.id != group.id { layout.move(.opening(existing), to: .panel(group.id)) }
                shown.append(existing)
            } else if let existing {
                let previous = layout.current.nodes[group.id]!
                layout.current.set(previous.tabs + [existing], selected: existing, in: group.id)
                shown.append(existing)
            } else {
                layout.open(item, at: .panel(group.id))
                if let tab = layout.current.nodes[group.id]?.selected { shown.append(tab) }
            }
        }
        if shown.indices.contains(selected) { layout.select(shown[selected]) }
    }
}
