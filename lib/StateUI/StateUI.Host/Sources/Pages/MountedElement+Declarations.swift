// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a page's chrome takes from the visible path, the same on every host: the declarations of the arrangements
/// around the page, from the outermost in, then those in the page's own tree.
/// Design: docs/design/host/pages.md#the-visible-path
extension MountedElement {
    /// The elements of `sought` this page's chrome takes, in the path's order, each with its level - 0 for the
    /// outermost arrangement's, the page's own last. A sheet and a sidebar view's sidebar start a path of their own, and
    /// a native collection's items belong to no page.
    public func declared(_ sought: NodeType) -> [(element: MountedElement, level: Int)] {
        let arrangements = arrangementsAround
        var found: [(element: MountedElement, level: Int)] = []
        for (level, arrangement) in arrangements.enumerated() {
            found += arrangement.slots.filter { $0.type == sought }.map { ($0, level) }
        }
        found += declarations(sought).map { ($0.element, arrangements.count) }
        return found
    }

    /// The arrangements around this element on its path, the outermost first: up to its window, a sidebar view's
    /// sidebar and a sheet stopping at theirs.
    var arrangementsAround: [MountedElement] {
        arrangements(look: false)
    }

    /// The arrangements whose bar's look this element's bar wears, the outermost first: those around it on its path -
    /// on past a sheet to the view presenting it - and a sidebar's own sidebar view, whose bar is both its panes'.
    /// Design: docs/design/host/pages.md#the-bar-a-path-declares
    var barArrangements: [MountedElement] {
        arrangements(look: true)
    }

    private func arrangements(look: Bool) -> [MountedElement] {
        var arrangements: [MountedElement] = []
        var (child, each) = (self, parent)
        while let element = each, element.type != .window, look || element.type != .sheet {
            if element.type == .sidebarView, element.children.first === child {
                if look { arrangements.insert(element, at: 0) }
                break
            }
            if NodeType.pageTypes.contains(element.type) { arrangements.insert(element, at: 0) }
            (child, each) = (element, element.parent)
        }
        return arrangements
    }

    /// The elements of `sought` in this element's tree, in the tree's order, each with its depth - how many
    /// elements stand between this one and it - looking into none of them, into no collection's items and into no
    /// toolbar standing in content (`keepsWhatItHolds`). A view wrapping its content counts as one with it, as an
    /// anchor does with what it holds: its content stands at its depth, and a wrapper's own structure - an inset's
    /// layer, a scope's parking place - is passed by.
    /// Design: docs/design/host/pages.md#a-pages-actions
    func declarations(_ sought: NodeType, depth: Int = 0) -> [(element: MountedElement, depth: Int)] {
        // A toolbar's groups are its own: the walk that finds a page's declarations starts at no toolbar.
        guard type != .toolbar else { return [] }
        return children.flatMap { child -> [(element: MountedElement, depth: Int)] in
            if child.type == sought { return [(child, depth)] }
            guard standsOnItsPath(child) else { return [] }
            let deeper = wrapsContent || type == .anchor ? depth : depth + 1
            // What is written on a collection is the page's as on any view; its items are its own.
            if child.type == .itemsView { return child.children.filter { $0.type == sought }.map { ($0, deeper) } }
            return child.keepsWhatItHolds ? [] : child.declarations(sought, depth: deeper)
        }
    }
}
