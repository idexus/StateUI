// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The places one pass of a workspace stands on its element, ordered by identity rather than by the tree, and the
/// arrangement naming each of them.
/// Design: docs/design/host/workspace.md#one-element-many-places
@MainActor
struct SplitWorkspacePlaces<Item: SplitItem, Content: Views> {
    let model: SplitLayout<Item>
    let tab: @MainActor (SplitTabContext<Item>) -> SplitTab<Content>
    let shape: BoxShape
    let empty: (@MainActor (SplitGroupContext<Item>) -> [Node])?
    let tools: (@MainActor (SplitGroupContext<Item>) -> [Node])?
    let address: (@MainActor (SplitSelection<Item>) -> String?)?
    let shown: Set<SplitTabID>
    let dropping: SplitDrop?
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    func nodes() -> [Node] {
        let locations = model.index
        let groups = model.allGroups.sorted { $0.rawValue < $1.rawValue }
        let contexts = Dictionary(uniqueKeysWithValues: model.openTabs.map { ($0.id, $0) })
        var described: [SplitTabID: SplitTab<Content>] = [:]
        func descriptor(_ id: SplitTabID) -> SplitTab<Content>? {
            if let known = described[id] { return known }
            guard let context = contexts[id] else { return nil }
            let made = tab(context)
            described[id] = made
            return made
        }
        func context(_ group: SplitNodeID) -> SplitGroupContext<Item>? {
            guard let region = locations.regions[group], let domain = model.regionDomains[region] else { return nil }
            return SplitGroupContext(id: group, region: region, domain: domain, selected: model.selected(in: group).flatMap { contexts[$0] })
        }
        let words = LibraryWords.inSystemLanguage.workspace
        // A group by its region and the tab it shows, as the menus and the picker name it.
        func name(_ group: SplitNodeID, _ index: Int) -> String {
            let region = locations.regions[group].flatMap { model.regionTitles[$0] } ?? ""
            let shown = model.selected(in: group).flatMap { descriptor($0)?.title } ?? ""
            let named = [region, shown].filter { !$0.isEmpty }.joined(separator: " · ")
            return named.isEmpty ? "\(words.panel) \(index + 1)" : named
        }
        let names = Dictionary(uniqueKeysWithValues: groups.enumerated().map { ($1, name($1, $0)) })
        func domain(_ group: SplitNodeID) -> Item.Domain? { locations.regions[group].flatMap { model.regionDomains[$0] } }
        var places: [Node] = []
        for group in groups {
            places.append(SplitPanel(shape: shape).node.identified(.frame(group)))
        }
        for opening in model.tabOrder where shown.contains(opening) {
            guard let made = descriptor(opening), let item = model.items[opening] else { continue }
            places.append(ZStack { made.content() }.clipsContent(true).node.identified(.content(opening, item: AnyHashable(item))))
        }
        for group in groups where model.tabIDs(in: group).isEmpty {
            guard let empty, let context = context(group) else { continue }
            // What an empty panel shows stands in its middle at its own size.
            var column = Stack(.vertical)
            column.node.children = empty(context)
            let shown = column.spacing(8).horizontalAlignment(.center).verticalAlignment(.center)
            places.append(ZStack { shown }.clipsContent(true).node.identified(.empty(group)))
        }
        // Over the contents and under the headers, so a content reaching under its header passes beneath the ground
        // and its edge.
        for group in groups {
            places.append(SplitHeaderGround().node.identified(.headerGround(group)))
        }
        for group in groups {
            places.append(SplitHeaderEdge().node.identified(.headerEdge(group)))
        }
        for group in groups {
            let title = model.tabIDs(in: group).isEmpty ? locations.regions[group].flatMap { model.regionTitles[$0] } ?? "" : ""
            places.append(SplitGroupHeader(placeholder: title, name: names[group] ?? title).node.identified(.header(group)))
        }
        // Every opening has its tab, placed or not, so a tab keeps its life when a layout leaves it out.
        for opening in model.tabOrder {
            guard let made = descriptor(opening) else { continue }
            let selected = locations.groups[opening].map { model.selected(in: $0) == opening } ?? false
            let siblings = locations.groups[opening].map { model.tabIDs(in: $0) } ?? []
            let position = (siblings.firstIndex(of: opening) ?? -1) + 1
            let button = SplitTabButton(title: made.title, icon: made.icon, selected: selected, position: position,
                                        count: position > 0 ? siblings.count : 0, tab: opening, perform: perform)
            places.append(button.node.identified(.tab(opening)))
        }
        var toolNodes: [SplitNodeID: [Node]] = [:]
        for group in groups {
            var row = Stack(.horizontal)
            if let tools, let context = context(group) {
                toolNodes[group] = tools(context)
                row.node.children = (toolNodes[group] ?? []).map { node in
                    var scoped = node
                    // A button asking for no look of its own wears the panel's tools' plain one; a toggle saying no
                    // form takes a toolbar's, a button that stays pressed while it is on, as plain as the tools.
                    let unstyled = scoped.properties[StyledElementContract.style.token] == nil
                    if scoped.type == ButtonContract.nodeType, scoped.buttonKind == .button, unstyled {
                        scoped.properties[StyledElementContract.style.token] = .name(StyleKey<Button>.panelTool.name)
                    }
                    let kind = scoped.properties[ToggleContract.kind.token].flatMap(ToggleKind.init(memberValue:))
                    if scoped.type == ToggleContract.nodeType, (kind ?? .automatic) == .automatic {
                        scoped.write(ToggleContract.kind, .button)
                    }
                    if scoped.type == ToggleContract.nodeType, [nil, .automatic, .button].contains(kind), unstyled {
                        scoped.properties[StyledElementContract.style.token] = .name(StyleKey<Toggle>.panelTool.name)
                    }
                    guard let identity = node.identity else { return scoped }
                    scoped.identify(SplitToolIdentity(group: group, value: identity.value))
                    return scoped
                }
            }
            places.append(row.spacing(6).verticalAlignment(.center).node.identified(.tools(group)))
        }
        for group in groups {
            let entries = model.tabIDs(in: group).compactMap { id in
                descriptor(id).map {
                    SplitTabPicker.Entry(title: $0.title, icon: $0.icon, selected: model.selected(in: group) == id, id: id)
                }
            }
            typealias Command = SplitGroupMenu.Command
            let layout = [
                Command(title: words.splitRight, icon: .splitRight, action: .split(group, toward: .end)),
                Command(title: words.splitDown, icon: .splitDown, action: .split(group, toward: .bottom)),
            ]
            var apart: [Command] = [], closing: [Command] = []
            // An address is made as the menu is: where none is, the tab only stays.
            if let address, let selected = model.selected(in: group) {
                if let made = model.selection(of: .tab(selected)).flatMap(address) {
                    apart.append(Command(title: words.openSeparately, icon: .newWindow, action: .openSeparately(made)))
                }
                if model.tabIDs(in: group).count > 1, let made = model.selection(of: .node(group)).flatMap(address) {
                    apart.append(Command(title: words.openPanelSeparately, icon: .newWindow, action: .openSeparately(made)))
                }
            }
            if let selected = model.selected(in: group) {
                closing.append(Command(title: words.closeTab, icon: .close, action: .close(.tab(selected))))
                closing.append(Command(title: words.closePanel, icon: .close, action: .close(.node(group))))
            }
            // The other panels of its domain: the moves a drop on their middle makes.
            let others = groups.filter { $0 != group && domain($0) == domain(group) }
            let tabMoves = model.selected(in: group).map { tab in
                others.map { (title: names[$0] ?? "", action: SplitWorkspaceAction.move(.tab(tab), to: .group($0))) }
            } ?? []
            let panelMoves = model.tabIDs(in: group).isEmpty ? [] : others.map {
                (title: names[$0] ?? "", action: SplitWorkspaceAction.move(.node(group), to: .group($0)))
            }
            let menu = SplitGroupMenu(tabs: [], tools: toolNodes[group] ?? [], layout: layout, apart: apart,
                                      closing: closing, tabMoves: tabMoves, panelMoves: panelMoves, perform: perform)
            places.append(menu.node.identified(.menu(group)))
            // Where the tabs do not fit, their button stands; where it does not either, the `…` listing them.
            // Design: docs/design/host/workspace.md#a-headers-tabs
            guard !entries.isEmpty else { continue }
            let listing = SplitGroupMenu(tabs: entries, tools: toolNodes[group] ?? [], layout: layout, apart: apart,
                                         closing: closing, tabMoves: tabMoves, panelMoves: panelMoves, perform: perform)
            places.append(listing.node.identified(.menuWithTabs(group)))
            let icon = model.selected(in: group).flatMap { descriptor($0)?.icon }
            places.append(SplitTabPicker(tabs: entries, icon: icon, perform: perform).node.identified(.tabPicker(group)))
        }
        places.append(SplitDropPreview(shape: shape).node.identified(.preview))
        let choices = groups.map { (title: names[$0] ?? "", active: $0 == model.active, id: $0) }
        places.append(SplitGroupPicker(groups: choices, perform: perform).node.identified(.picker))
        return places
    }

    /// Each boundary's divider place and the direction it runs, which the differ lays after the places with the
    /// room the workspace gives them.
    /// Design: docs/design/host/workspace.md#measuring-the-tree
    func dividers() -> [(place: SplitPlace, direction: Orientation)] {
        model.boundaries.sorted { ($0.0.rawValue, $0.1.rawValue) < ($1.0.rawValue, $1.1.rawValue) }
            .map { (place: .divider($0.0, after: $0.1), direction: $0.2) }
    }

    /// The tree a host lays the places out by, naming each place by the element `place` finds for it, and the tree a
    /// drop under way would leave - worked out by the same edit the drop makes, so nothing a drop would not do shows.
    func arrangement(_ place: (SplitPlace) -> ElementID?) -> (SplitWorkspaceArrangement, SplitWorkspacePreview?) {
        guard let preview = place(.preview) else { preconditionFailure("A workspace has no place for its drop preview.") }
        let arrangement = SplitWorkspaceArrangement(root: model.workspaceTree(place), inset: shape.panelInset, preview: preview,
                                                    maximized: model.workspaceMaximized,
                                                    variant: model.other == nil ? nil : model.variant, active: model.active,
                                                    picker: place(.picker))
        guard let dropping else { return (arrangement, nil) }
        var candidate = model
        guard (try? candidate.move(dropping.source, to: dropping.target)) != nil, candidate.revision != model.revision,
              let focus = candidate.active else { return (arrangement, nil) }
        return (arrangement, SplitWorkspacePreview(root: candidate.workspaceTree(place, previewing: true), focus: focus,
                                                   maximized: candidate.workspaceMaximized))
    }
}

/// A panel tool's identity within its group, so two groups' tools can share an `.id`.
private struct SplitToolIdentity: Hashable {
    let group: SplitNodeID
    let value: AnyHashable
}

private extension Node {
    func identified(_ place: SplitPlace) -> Node {
        var copy = self
        copy.identify(place)
        return copy
    }
}

private extension BoxShape {
    // A square content corner stays inside a rounded panel's outline.
    var panelInset: Double {
        switch self {
        case .rectangle: 1
        case .roundedRectangle(let radius): (max(0, radius) * 0.3).rounded(.up) + 1
        case .ellipse, .capsule: 8
        }
    }
}
