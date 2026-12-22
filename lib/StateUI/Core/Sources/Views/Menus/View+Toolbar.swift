// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension View {
    /// The actions on the bar of the page this stands in - or, declared on a
    /// stack or tabs, on the bar of every page they show, and on a sidebar view,
    /// on the parts of its bar they name - declared where the state they
    /// follow lives.
    ///
    ///     VStack { … }
    ///         .toolbar {
    ///             Button("Add") { items.append(Item()) }
    ///             Button("Delete") { remove(selected) }
    ///                 .isEnabled(selected != nil)
    ///         }
    ///
    /// They are built with the body declaring them, so an item follows the
    /// state it reads. A page's stand on its own bar while it is shown - a
    /// sidebar view's sidebar and its detail each on their own, a page pushed
    /// onto a stack with none of the page under it - and go with it; a stack's
    /// or tabs' stand over every page they show, a sidebar view's over every
    /// page of their part. Each item or `ToolbarGroup` says where it stands
    /// with `.placement`. At an edge they stand by their order, then the
    /// arrangements' and a page's views further out at the edge, those further
    /// in nearer the title, then as declared. Declared on a disabled view, its
    /// items are disabled with it.
    ///
    /// Given `.bottom`, the items stand on a bar at the page's foot instead -
    /// a desktop's thin status bar, a phone's bottom toolbar - by the same
    /// rules; an inset at the page's foot stands above them.
    ///
    /// - Parameters:
    ///   - edge: the edge of the page whose bar the items stand on.
    ///   - content: the items and groups, in reading order.
    public func toolbar(_ edge: ToolbarEdge = .top, @ToolbarBuilder _ content: () -> ToolbarContent) -> Modified {
        let groups = content().groups(standingAt: edge, searchLeftOut: SearchField.offTheFoot)
        // After the element's own children; the host finds them by type.
        // Design: docs/design/views/modifiers.md#slot-children
        return modified { $0.children.append(contentsOf: groups) }
    }
}

extension ToolbarContent {
    /// The groups as they stand on a bar at `edge` - a page's slot and a `Toolbar` alike: off the top a search is
    /// left out, said by `searchLeftOut`, and each group says its edge; each group and item is dressed for the edge.
    @MainActor
    func groups(standingAt edge: ToolbarEdge, searchLeftOut: String) -> [Node] {
        var groups = self.groups
        if edge != .top {
            // A page's search stands on its top bar alone.
            let searching = groups.count
            groups.removeAll { $0.children.contains { $0.type == .toolbarSearchField } }
            if groups.count < searching { complain(searchLeftOut, code: .unsupportedContext) }
            for index in groups.indices {
                groups[index].write(ToolbarGroupContract.barEdge, edge)
                // A lone item's group is who its item is on this bar, apart from the same id on the view's other bar.
                if let alone = groups[index].identity?.value.base as? StandingAlone {
                    groups[index].identify(StandingAlone(item: alone.item, edge: edge))
                }
            }
        }
        // Each group and item dressed for this bar's edge, an extension's own item as its role's (BarStyles.swift).
        for index in groups.indices {
            groups[index].barStanding = BarStanding(author: ToolbarGroupContract.nodeType, edge: edge)
            for item in groups[index].children.indices {
                let child = groups[index].children[item]
                let author = child.barStanding?.author ?? BarRole.of(child.type)?.target
                groups[index].children[item].barStanding = author.map { BarStanding(author: $0, edge: edge) }
            }
        }
        return groups
    }
}
