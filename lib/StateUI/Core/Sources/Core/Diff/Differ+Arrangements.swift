// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An arrangement stands where a page stands, every element keeps what its contract declares, and a place is a
// layout's own; anything else is left out or said, once.
// Design: docs/design/views/pages.md#an-arrangement-is-a-view
// Design: docs/design/contracts/README.md#what-an-element-does-not-wear

extension Differ {
    /// Whether `child` may stand under `parent`, whose page positions `placer` stands, nil where none: an
    /// arrangement only where a page stands, a sidebar view only at the root of a window or of a sheet.
    func standsWhereItMay(_ child: RenderedNode, under parent: NodeType, placedBy placer: NodeType?) -> Bool {
        guard NodeType.arrangements.contains(child.type) else { return true }

        if child.type == .sidebarView, let placer, placer != .window, placer != .sheet {
            complain(
                "SidebarView stands as the root of a window or of a sheet, and was left out of \(placer.name)")
            return false
        }
        guard placer == nil else { return true }

        complain(
            "\(child.type.name) stands where a page stands - a window's view, or a page of an arrangement - "
                + "and was left out of \(parent.name)")
        return false
    }

    /// Says once a place `child` was given for a layout it does not stand in - a grid's row or column outside a
    /// Grid, an area outside a ZStack: the layout it stands in places it by its own rule.
    func saysAPlaceForAnotherLayout(_ child: RenderedNode, under parent: NodeType) {
        // A view on an anchor stands where the anchor does.
        guard parent != .anchor else { return }
        if child.type == .anchor, let held = child.children.first { return saysAPlaceForAnotherLayout(held, under: parent) }
        guard !child.properties.isEmpty else { return }

        for (layout, members) in Self.placements where parent != layout {
            for member in members where child.properties[member] != nil {
                complain(
                    "\(child.type.name)'s \(member.name) places it in a \(layout.name), and it stands in a "
                        + "\(parent.name)")
            }
        }
    }

    /// The places a layout gives its children, by the layout giving them - made once, asked of every child.
    private static let placements: [(layout: NodeType, members: [PropertyKey])] = [
        (.grid, [.gridRow, .gridColumn, .gridRowSpan, .gridColumnSpan]),
        (.splitView, [.splitLength]),
        (.zStack, [.area]),
    ]
}

extension Node {
    /// The node without what its contract does not wear: a member written where nothing declares it would reach a
    /// host with nothing to act on. An arrangement fills where a page stands, so a view's width, margin or gesture
    /// written on it is one of these.
    mutating func keepingDeclared() {
        guard let contract = contract ?? Self.builtIn[type] else { return }
        let id = ObjectIdentifier(contract)
        let declared: Declared
        if let known = Self.members[id] {
            declared = known
        } else {
            declared = Self.declared(by: contract)
            Self.members[id] = declared
        }

        // What is left out, in name order; nothing is sorted where nothing is.
        for prop in properties.keys.filter({ !declared.properties.contains($0) }).sorted() {
            leaveOut(prop.name)
            properties[prop] = nil
        }

        for prop in driven.keys.filter({ !declared.properties.contains($0) }).sorted() {
            leaveOut(prop.name)
            driven[prop] = nil
        }

        for index in controlStates.indices {
            let keys = controlStates[index].setters.keys
            for key in keys.filter({ !declared.properties.contains($0) }).sorted() {
                leaveOut(key.name)
                controlStates[index].setters[key] = nil
            }
        }

        for event in events.keys.filter({ !declared.events.contains($0) }).sorted() {
            leaveOut(event.name)
            events[event] = nil
        }
    }

    private func leaveOut(_ member: String) {
        if NodeType.arrangements.contains(type) {
            complain("\(type.name) fills where a page stands and takes no \(member): it was left out", code: .undeclaredMember)
        } else {
            complain("\(type.name) takes no \(member) - its contract does not wear it: it was left out", code: .undeclaredMember)
        }
    }

    private typealias Declared = (properties: Set<PropertyKey>, events: Set<EventKey>)
    private static var members: [ObjectIdentifier: Declared] = [:]
    private static let builtIn = Dictionary(uniqueKeysWithValues: LibraryContracts.elements.map { ($0.nodeType, $0) })

    private static func declared(by contract: any ElementContract.Type) -> Declared {
        var properties: Set<PropertyKey> = []
        var events: Set<EventKey> = []
        for case let member as any DeclaredMember in contract.worn.flatMap({ $0.members }) {
            switch member.facts.kind {
            case .property: properties.insert(PropertyKey(key: member.memberKey))
            case .event: events.insert(EventKey(key: member.memberKey))
            case .act, .program: break
            }
        }
        return (properties, events)
    }
}
