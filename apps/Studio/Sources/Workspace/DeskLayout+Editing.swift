import StateUI

extension DeskLayout {
    mutating func open(_ item: DeskItem, at target: DeskTarget) {
        guard let region = destination(target), region.accepts(item), lastOpening < Int.max else { return }
        var draft = self
        draft.lastOpening += 1
        let tab = OpeningID(number: draft.lastOpening)
        draft.openings[tab] = item
        guard draft.insert([tab], selected: tab, at: target) else { return }
        let other: DeskVariant = variant == .landscape ? .portrait : .landscape
        if let group = draft.arrangements[other]?.groups.first(where: { $0.region == region })
            ?? draft.arrangements[other]?.groups.first(where: { $0.region?.accepts(item) == true }) {
            draft.arrangements[other]?.set(group.tabs + [tab], selected: group.selected ?? tab, in: group.id)
        }
        self = draft
    }

    mutating func split(_ group: Int, toward edge: DeskEdge) {
        var draft = self
        if draft.insert([], selected: nil, at: .edge(group, edge)) { self = draft }
    }

    @discardableResult
    mutating func move(_ source: DeskSource, to target: DeskTarget) -> Bool {
        guard let region = destination(target) else { return false }
        let group: DeskNode
        let tabs: [OpeningID]
        let selected: OpeningID?
        switch source {
        case .opening(let tab):
            guard let item = openings[tab], region.accepts(item) else { return false }
            guard let found = current.group(of: tab) else {
                var draft = self
                guard draft.insert([tab], selected: tab, at: target) else { return false }
                self = draft
                return true
            }
            (group, tabs, selected) = (found, [tab], tab)
        case .panel(let id):
            guard let found = current.nodes[id], found.isGroup, !found.tabs.isEmpty else { return false }
            (group, tabs, selected) = (found, found.tabs, found.selected)
        }
        guard tabs.allSatisfy({ openings[$0].map(region.accepts) == true }) else { return false }
        switch target {
        case .panel(let id, let before) where id == group.id:
            guard case .opening(let tab) = source, before != tab else { return false }
            var ordered = group.tabs.filter { $0 != tab }
            let index = before.flatMap { ordered.firstIndex(of: $0) } ?? ordered.endIndex
            ordered.insert(tab, at: index)
            guard ordered != group.tabs else { return false }
            current.set(ordered, selected: tab, in: id)
            activate(id)
            return true
        case .edge(let id, _) where id == group.id && tabs == group.tabs: return false
        case .between(_, let first, let second) where source == .panel(group.id) && [first, second].contains(group.id): return false
        default: break
        }
        var draft = self
        let movesGroup = group.tabs == tabs
        if movesGroup {
            if let reordered = draft.reorder(group.id, to: target) {
                guard reordered else { return false }
                draft.activate(group.id)
                self = draft
                return true
            }
            if case .panel = target {
                for tab in tabs { draft.current.remove(tab) }
                guard draft.insert(tabs, selected: selected, at: target) else { return false }
                draft.removeEmptyGroup(group.id)
            } else {
                let revisedTarget = draft.targetAfterRemoving(group.id, target)
                guard draft.detachForMove(group),
                      draft.insert(tabs, selected: selected, at: revisedTarget, reusing: group.id) else { return false }
            }
        } else {
            for tab in tabs { draft.current.remove(tab) }
            guard draft.insert(tabs, selected: selected, at: target) else { return false }
        }
        self = draft
        return true
    }

    private mutating func reorder(_ id: Int, to target: DeskTarget) -> Bool? {
        guard let parent = current.parent(of: id), parent.region != nil, case .split(let axis, let parts) = parent.content else { return nil }
        var remaining = parts.filter { $0 != id }
        let index: Int
        switch target {
        case .edge(let anchor, let edge):
            guard edge.axis == axis, let offset = remaining.firstIndex(of: anchor) else { return nil }
            index = offset + (edge.comesFirst ? 0 : 1)
        case .between(let branch, let first, let second) where branch == parent.id:
            guard first != id, second != id, let offset = remaining.firstIndex(of: second) else { return false }
            index = offset
        default: return nil
        }
        remaining.insert(id, at: index)
        guard remaining != parts else { return false }
        current.nodes[parent.id]?.content = .split(axis, remaining)
        return true
    }

    private func targetAfterRemoving(_ id: Int, _ target: DeskTarget) -> DeskTarget {
        guard let parent = current.parent(of: id), parent.region != nil, parent.children.count == 2,
              let next = parent.children.first(where: { $0 != id }) else { return target }
        switch target {
        case .edge(let anchor, let edge) where anchor == parent.id: return .edge(next, edge)
        case .between(let split, let first, let second):
            return .between(parent: split, first: first == parent.id ? next : first, second: second == parent.id ? next : second)
        default: return target
        }
    }

    private mutating func detachForMove(_ group: DeskNode) -> Bool {
        let parent = current.parent(of: group.id)
        if let parent, parent.region == group.region {
            current.set([], selected: nil, in: group.id)
            removeEmptyGroup(group.id)
        } else {
            guard lastNode < Int.max else { return false }
            lastNode += 1
            let replacement = DeskNode(id: lastNode, region: group.region, content: .group([], selected: nil))
            current.nodes[lastNode] = replacement
            current.replace(group.id, with: lastNode, under: parent)
            current.nodes[group.id] = nil
        }
        return true
    }

    func destination(_ target: DeskTarget) -> DeskRegion? {
        switch target {
        case .panel(let id, let before):
            guard let group = current.nodes[id], group.isGroup, before.map(group.tabs.contains) ?? true else { return nil }
            return group.region
        case .edge(let id, _): return current.nodes[id]?.region
        case .between(let parent, let first, let second):
            guard let node = current.nodes[parent], let i = node.children.firstIndex(of: first),
                  i + 1 < node.children.count, node.children[i + 1] == second else { return nil }
            return node.region
        }
    }

    private mutating func insert(_ tabs: [OpeningID], selected: OpeningID?, at target: DeskTarget, reusing existing: Int? = nil) -> Bool {
        guard let region = destination(target) else { return false }
        if case .panel(let id, let before) = target, let group = current.nodes[id] {
            var ordered = group.tabs
            ordered.insert(contentsOf: tabs, at: before.flatMap { ordered.firstIndex(of: $0) } ?? ordered.endIndex)
            current.set(ordered, selected: selected ?? group.selected, in: id)
            activate(id)
            return true
        }
        guard lastNode < Int.max - 1 else { return false }
        if existing == nil { lastNode += 1 }
        let new = existing ?? lastNode
        current.nodes[new] = DeskNode(id: new, region: region, content: .group(tabs, selected: selected))
        switch target {
        case .edge(let id, let edge):
            let parent = current.parent(of: id)
            if let parent, case .split(let axis, var children) = parent.content,
               axis == edge.axis, parent.region == region, let i = children.firstIndex(of: id) {
                current.giveShare(to: new, from: [id], fraction: 0.5, in: parent.id, along: axis)
                children.insert(new, at: i + (edge.comesFirst ? 0 : 1))
                current.nodes[parent.id]?.content = .split(axis, children)
            } else {
                lastNode += 1
                let split = lastNode
                var ancestor = parent
                var depth = 1
                while let node = ancestor {
                    depth += 1
                    ancestor = current.parent(of: node.id)
                }
                guard depth + current.levels(below: id) <= 64 else { return false }
                current.nodes[split] = DeskNode(id: split, region: region, content: .split(edge.axis, edge.comesFirst ? [new, id] : [id, new]))
                current.replace(id, with: split, under: parent)
            }
        case .between(let parent, let first, let second):
            guard let node = current.nodes[parent], case .split(let axis, var children) = node.content,
                  let i = children.firstIndex(of: first) else { return false }
            current.giveShare(to: new, from: [first, second], fraction: 0.25, in: parent, along: axis)
            children.insert(new, at: i + 1)
            current.nodes[parent]?.content = .split(axis, children)
        case .panel: return false
        }
        activate(new)
        return true
    }

    mutating func unplace(_ tab: OpeningID) {
        guard current.group(of: tab) != nil else { return }
        current.remove(tab)
    }

    mutating func removeEmptyGroup(_ id: Int) {
        guard let group = current.nodes[id], group.isGroup, group.tabs.isEmpty,
              let parent = current.parent(of: id), parent.region == group.region,
              case .split(let axis, let parts) = parent.content else { return }
        let remaining = parts.filter { $0 != id }
        if remaining.count == 1, let survivor = remaining.first {
            let outer = current.parent(of: parent.id)
            current.replace(parent.id, with: survivor, under: outer)
            current.nodes[parent.id] = nil
        } else {
            current.nodes[parent.id]?.sizes[panel: .number(id), along: axis.orientation] = nil
            current.nodes[parent.id]?.content = .split(axis, remaining)
        }
        current.nodes[id] = nil
    }

    func closeTicket(_ source: DeskSource) -> CloseTicket? {
        switch source {
        case .opening(let id):
            guard let group = current.group(of: id) else { return nil }
            return CloseTicket(source: source, group: group.id, ids: [id], variant: variant, generation: generation)
        case .panel(let id):
            guard let group = current.nodes[id], group.isGroup else { return nil }
            return CloseTicket(source: source, group: id, ids: group.tabs, variant: variant, generation: generation)
        }
    }

    @discardableResult
    mutating func close(_ ticket: CloseTicket) -> Bool {
        var draft = self
        draft.variant = ticket.variant
        guard draft.closeTicket(ticket.source) == ticket else { return false }
        for variant in DeskVariant.allCases {
            draft.variant = variant
            for id in ticket.ids {
                let old = draft.current.group(of: id)
                draft.current.remove(id)
                if let old { draft.removeEmptyGroup(old.id) }
            }
            if variant == ticket.variant, case .panel = ticket.source { draft.removeEmptyGroup(ticket.group) }
            if draft.current.nodes[draft.current.active] == nil, let next = draft.current.groups.first { draft.current.active = next.id }
            let nodes = draft.current.nodes
            draft.current.maximized = draft.current.maximized.filter { nodes[$0.key] != nil && nodes[$0.value]?.selected != nil }
        }
        for id in ticket.ids {
            draft.openings[id] = nil
            if let key = draft.seedKeys.removeValue(forKey: id) { draft.closedSeeds.insert(key) }
        }
        draft.variant = variant
        guard draft != self else { return false }
        self = draft
        return true
    }
}

extension DeskArrangement {
    func levels(below id: Int) -> Int {
        1 + (nodes[id]?.children.map(levels).max() ?? 0)
    }

    mutating func replace(_ id: Int, with new: Int, under parent: DeskNode?) {
        transferSlot(from: id, to: new, under: parent)
        if let parent, case .split(let axis, let parts) = parent.content {
            nodes[parent.id]?.content = .split(axis, parts.map { $0 == id ? new : $0 })
        } else {
            root = new
        }
    }
}

struct CloseTicket: Equatable {
    let source: DeskSource
    let group: Int
    let ids: [OpeningID]
    let variant: DeskVariant
    let generation: UInt64
}
