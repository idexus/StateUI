import StateUI

/// Window coordinates for hit testing a native drag. Only legal targets obtain a preview.
@MainActor final class DeskGeometry {
    struct Preview {
        let layout: DeskLayout
        let group: Int
        let target: DeskTarget
        let source: DeskSource
    }

    var surface = Rect.zero
    var panels: [Int: Rect] = [:]
    var headers: [Int: Rect] = [:]
    var tabs: [OpeningID: Rect] = [:]
    @State var preview: Preview?
    private var held: CloseTicket?

    func receive(_ source: DeskSource, phase: GesturePhase, point: Point, direction: LayoutDirection, session: DeskSession) {
        defer { if phase == .ended || phase == .cancelled { held = nil; preview = nil } }
        if phase == .cancelled { return }
        let layout = session.layout
        if phase == .began {
            held = layout.closeTicket(source)
            preview = nil
        }
        guard let held, held == layout.closeTicket(source) else { preview = nil; return }
        let point = Point(x: surface.x + point.x, y: surface.y + point.y)
        guard let target = target(at: point, layout: layout, direction: direction, narrow: session.narrow) else {
            preview = nil
            return
        }
        var candidate = layout
        guard candidate.move(source, to: target) else {
            preview = nil
            return
        }
        if phase == .ended {
            guard preview?.layout == candidate, preview?.target == target, preview?.source == source else { return }
            session.layout = candidate
        } else if preview?.layout != candidate || preview?.target != target || preview?.source != source {
            preview = Preview(layout: candidate, group: candidate.current.active, target: target, source: source)
        }
    }

    func discardClosedParts(of layout: DeskLayout) {
        let nodes = Set(layout.arrangements.values.flatMap { $0.nodes.keys })
        panels = panels.filter { nodes.contains($0.key) }
        headers = headers.filter { nodes.contains($0.key) }
        tabs = tabs.filter { layout.openings[$0.key] != nil }
    }

    func target(at point: Point, layout: DeskLayout, direction: LayoutDirection, narrow: Bool) -> DeskTarget? {
        let tree = layout.current
        func shown(_ id: Int) -> [Int] {
            if let picked = tree.maximized[id], picked != id { return [picked] }
            guard let node = tree.nodes[id] else { return [] }
            return node.isGroup ? [id] : node.children.flatMap(shown)
        }
        let visible = Set(narrow ? [tree.active] : shown(tree.root))
        let rtl = direction == .rightToLeft
        for parent in tree.nodes.values.sorted(by: { $0.id < $1.id }) {
            guard parent.region != nil, case .split(let axis, let parts) = parent.content else { continue }
            for (first, second) in zip(parts, parts.dropFirst()) {
                guard let a = bounds(of: first, in: tree, visible: visible),
                      let b = bounds(of: second, in: tree, visible: visible) else { continue }
                if axis == .row {
                    let across = rtl ? (b.x + b.width + a.x) / 2 : (a.x + a.width + b.x) / 2
                    if abs(point.x - across) <= 6, point.y >= max(a.y, b.y), point.y < min(a.y + a.height, b.y + b.height) {
                        return .between(parent: parent.id, first: first, second: second)
                    }
                } else {
                    let down = (a.y + a.height + b.y) / 2
                    if abs(point.y - down) <= 6, point.x >= max(a.x, b.x), point.x < min(a.x + a.width, b.x + b.width) {
                        return .between(parent: parent.id, first: first, second: second)
                    }
                }
            }
        }
        for group in tree.groups where visible.contains(group.id) {
            guard let rect = panels[group.id], rect.contains(point) else { continue }
            if headers[group.id]?.contains(point) == true {
                let before = group.tabs.first { tab in
                    guard let place = tabs[tab] else { return false }
                    return rtl ? point.x > place.x + place.width / 2 : point.x < place.x + place.width / 2
                }
                return .panel(group.id, before: before)
            }
            let dx = (point.x - rect.x) / rect.width, dy = (point.y - rect.y) / rect.height
            let edges: [(Double, DeskEdge)] = [(dx, rtl ? .end : .start), (1 - dx, rtl ? .start : .end), (dy, .top), (1 - dy, .bottom)]
            if let edge = edges.min(by: { $0.0 < $1.0 }), edge.0 < 0.25 { return .edge(group.id, edge.1) }
            return .panel(group.id)
        }
        return nil
    }

    private func bounds(of id: Int, in tree: DeskArrangement, visible: Set<Int>) -> Rect? {
        let rects = tree.descend(id).filter(visible.contains).compactMap { panels[$0] }
        guard let first = rects.first else { return nil }
        return rects.dropFirst().reduce(first) { a, b in
            let x = min(a.x, b.x), y = min(a.y, b.y)
            return Rect(x: x, y: y, width: max(a.x + a.width, b.x + b.width) - x, height: max(a.y + a.height, b.y + b.height) - y)
        }
    }
}

private extension Rect {
    func contains(_ point: Point) -> Bool {
        point.x >= x && point.y >= y && point.x < x + width && point.y < y + height
    }
}
