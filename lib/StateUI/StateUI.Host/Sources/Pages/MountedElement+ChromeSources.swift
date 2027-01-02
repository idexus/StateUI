// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a render changes of the windows' chrome, the same on every host: whether it made, let go of or changed an
/// element the chrome is made of, put declarations in a new order, or turned the enablement of a branch holding
/// one. A render that did none of it shows no window again.
/// Design: docs/design/host/pages.md#a-render-that-touches-the-chrome
extension MountedElement {
    /// A render made this element, or lets go of it.
    func madeOrLeftByRender() {
        touchesItsToolbar()
        roomTakerCameOrWent()
        if Self.chromeTypes.contains(type), !standsInAToolbar, standsOnAPagesPath { tree?.chromeTouched = true }
    }

    /// This element turned into a view wrapping its content, or out of one: the chrome follows where a child of it
    /// holds a declaration - its structure's the page takes no longer, or takes now; its content's at another depth.
    func contentRoleTurned() {
        guard let tree, !tree.chromeTouched, standsOnAPagesPath else { return }
        if children.contains(where: \.holdsDeclarations) { tree.chromeTouched = true }
    }

    /// A render changed this element's `changed` values, its handlers or which children it holds.
    func changedByRender(_ changed: Set<PropertyKey>) {
        touchesItsToolbar()
        measureMoved(changed)
        guard let tree, !tree.chromeTouched else { return }

        if makesChrome || changed.contains(.isEnabled) && holdsDeclarations && standsOnAPagesPath { tree.chromeTouched = true }
    }

    /// A render arranged this element's children anew, where it held `before`: the chrome follows where it is made
    /// of the element, or where the children it kept stand in a new order and one holds a declaration.
    func arrangedByRender(from before: [MountedElement]) {
        touchesItsToolbar(itself: true)
        measureMoved()
        guard let tree, !tree.chromeTouched else { return }
        guard !makesChrome else {
            tree.chromeTouched = true
            return
        }

        let (wasHeld, isHeld) = (Set(before.map(ObjectIdentifier.init)), Set(held.map(ObjectIdentifier.init)))
        let keptBefore = before.lazy.filter { isHeld.contains(ObjectIdentifier($0)) }
        let keptNow = held.lazy.filter { wasHeld.contains(ObjectIdentifier($0)) }
        if !keptBefore.elementsEqual(keptNow, by: ===) { reorderedByRender() }
    }

    /// A render put this element's children in a new order.
    func reorderedByRender() {
        touchesItsToolbar(itself: true)
        guard let tree, !tree.chromeTouched else { return }

        let onThePath = { (child: MountedElement) in self.standsOnItsPath(child) || self.stoodOnItsPath(child) }
        if makesChrome || standsOnAPagesPath && held.contains(where: { onThePath($0) && $0.holdsDeclarations }) {
            tree.chromeTouched = true
        }
    }

    /// Whether the chrome is made of this element: a window, its scene and application, an arrangement of pages or
    /// a page, a declaration the chrome takes, or what one holds.
    var makesChrome: Bool {
        if Self.chromeTypes.contains(type) { return !standsInAToolbar && standsOnAPagesPath }

        var each = parent
        while let element = each, element.type != .window, !NodeType.pageTypes.contains(element.type) {
            if Self.shownInChrome.contains(element.type) { return !element.standsInAToolbar && element.standsOnAPagesPath }
            each = element.parent
        }
        return false
    }

    /// Whether this element stands on its page's path: no view wrapping its content holds it in its own structure - an
    /// inset's layer, a scope's parking place - on the way up to the page. A sheet is its window's wherever the view
    /// presenting it stands, and starts a path of its own.
    var standsOnAPagesPath: Bool {
        var (child, each) = (self, parent)
        while let element = each, child.type != .sheet, element.type != .window, !NodeType.pageTypes.contains(element.type) {
            if !element.standsOnItsPath(child) { return false }
            (child, each) = (element, element.parent)
        }
        return true
    }

    /// Whether a declaration the chrome takes stands in this element's tree, as a page's path finds them: looking
    /// into no other slot, into no collection's items and into no toolbar standing in content.
    var holdsDeclarations: Bool {
        if Self.shownInChrome.contains(type) { return !standsInAToolbar }
        if type == .itemsView { return held.contains { Self.shownInChrome.contains($0.type) } }
        if keepsWhatItHolds { return false }
        return held.contains { standsOnItsPath($0) && $0.holdsDeclarations }
    }

    /// Whether `child` stands on a page's path through this element: every child, but of a view wrapping its content
    /// its content and what is declared on it alone - and a child leaving it as it stood before it left.
    func standsOnItsPath(_ child: MountedElement) -> Bool {
        guard wrapsContent, let place = writingOrder[child.id] ?? formerWritingOrder?[child.id] else { return true }
        return place == 0 || Self.shownInChrome.contains(child.type)
    }

    /// The children of a view wrapping its content that stand on a page's path holding a declaration; none for any
    /// other view, whose children all stand on it.
    var declaringOnItsPath: Set<ElementID> {
        guard wrapsContent else { return [] }
        return Set(held.lazy.filter { self.standsOnItsPath($0) && $0.holdsDeclarations }.map(\.id))
    }

    /// The children holding a declaration on a page's path through this view turned in a patch - a branch moved into
    /// its private structure and emptied in the same one included: the chrome is touched where the view stands on
    /// its page's path.
    func declaringTurned() {
        guard let tree, !tree.chromeTouched, standsOnAPagesPath else { return }
        tree.chromeTouched = true
    }

    /// Whether `child` stood on a page's path through this element before the patch being applied wrote its children
    /// anew; where none is being applied, whether it stands there.
    func stoodOnItsPath(_ child: MountedElement) -> Bool {
        guard wrapsContent, let place = formerWritingOrder?[child.id] else { return standsOnItsPath(child) }
        return place == 0 || Self.shownInChrome.contains(child.type)
    }

    /// Whether what this element holds is its own, on no page's path: a slot, a collection's items, and a toolbar
    /// standing in content, whose groups are the toolbar's.
    /// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
    var keepsWhatItHolds: Bool {
        NodeType.slotTypes.contains(type) || type == .itemsView || type == .toolbar
    }

    /// Whether this element is a group of a toolbar standing in content: the toolbar's own, no declaration of a page.
    var standsInAToolbar: Bool {
        type == .toolbarGroup && parent?.type == .toolbar
    }

    /// A render changed this element: where it stands in a toolbar standing in content - or, `itself`, is one whose
    /// groups it arranged - that toolbar shows its bar again. A page's own bars are the chrome's.
    /// Design: docs/design/host/pages.md#a-toolbar-standing-in-content
    private func touchesItsToolbar(itself: Bool = false) {
        guard let tree else { return }
        var each = itself ? self : parent
        while let element = each, element.type != .window, !NodeType.pageTypes.contains(element.type) {
            if element.type == .toolbar { return tree.touched(toolbar: element) }
            each = element.parent
        }
    }

    /// The declarations the chrome takes from a page's path and shows - its actions, its menus, its overlays: a change
    /// inside one shows the chrome again.
    private static let shownInChrome: Set<NodeType> = [.toolbarGroup, .menuBar, .overlay]

    /// The elements the chrome is made of by their type.
    private static let chromeTypes = shownInChrome.union(NodeType.pageTypes).union([.application, .scene, .window, .sheet])
}
