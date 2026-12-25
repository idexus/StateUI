// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An element's children matched against the last render's - by `.id()`, then by
// builder path, then by position - and patched.
// Design: docs/design/core/identity-and-diffing.md#keys

extension Differ {
    /// Matches this render's children against the last one's and patches each. An
    /// unchanged key sequence sends only the children with something to say; a
    /// changed one sends the complete list in order. The walk goes down through this frame too, kept small: the
    /// matching is done in a step of its own.
    /// Design: docs/design/core/identity-and-diffing.md#keys
    func reconcileChildren(
        of previous: RenderedNode?,
        node: Node,
        into patch: inout HostPatch,
        pagePlacer: NodeType? = nil,
        splitSizes: SplitSizeRecord? = nil
    ) -> [RenderedNode] {
        let matching = ChildMatching(previous?.children ?? [], under: node.type, known: node.identity)
        // What stands its children where a page stands: itself, or for an anchor what stands the anchor there.
        let placer = NodeType.pagePositions.contains(node.type) ? node.type : node.type == .anchor ? pagePlacer : nil
        // Where a page's view stands, the first child alone stands there too: the view, an anchor's or a wrapper's.
        let pageRoot = describesPageRoot ? node.children.indices.first : nil
        var children: [RenderedNode] = []
        var patches: [HostPatch] = []
        // What is declared on the node takes its path here, on the owner it landed on at last.
        // Design: docs/design/views/pages.md#what-an-arrangement-declares
        let written = Node.numberingDeclarations(node.children)

        for index in written.indices {
            // Set aside already, in a kept view that holds it.
            if node.parksScopedViews, let key = written[index].identity?.written, identityScopes.last?.current[key] != nil { continue }
            guard let work = childWork(written, at: index, matching: matching, under: patch.id, placer: placer,
                                       atPageRoot: index == pageRoot, inANewParent: previous == nil) else { continue }
            let complete = describeAll
            if work.movedWithinScope { describeAll = true }
            let child: RenderedNode
            var childPatch: HostPatch
            (child, childPatch) = element(work)
            if work.movedWithinScope, child.hasShownReadings { readsChanged = true }
            describeAll = complete
            guard standsWhereItMay(child, under: node.type, placedBy: placer) else {
                forget(child, replacing: true)
                continue
            }
            if !node.parksScopedViews { saysAPlaceForAnotherLayout(child, under: node.type) }
            if let key = work.reservedKey, let scope = identityScopes.last {
                childPatch.scopedIdentity = work.movedWithinScope || work.rendered == nil || childPatch.replace || complete
                record(child, from: work, in: scope, key: key, parked: node.parksScopedViews)
            }
            children.append(child)
            patches.append(childPatch)
        }

        if let splitSizes {
            insertSplitDividers(in: node, children: &children, patches: &patches, sizes: splitSizes,
                               matching: matching, under: patch.id)
        }
        arranged(children, patches, after: matching, into: &patch)
        return children
    }

    @inline(never)
    private func childWork(_ children: [Node], at index: Int, matching: ChildMatching,
                           under parent: ElementID, placer: NodeType?, atPageRoot: Bool, inANewParent: Bool) -> ElementWork? {
        let written = children[index]
        // A bar holds its items in native views of its own: no scope carries a group, or an item of one, to another bar.
        // Design: docs/design/core/identity-and-diffing.md#identity-across-branches
        // A list's entries are its own, known by its records: a record may be named as a view the scope keeps. So may the value a
        // page wears, a sheet's item or a tab's.
        let isABars = matching.isABarsGroup || written.type == .toolbarGroup
        let isAnEntry = matching.isAList && !NodeType.slotTypes.contains(written.type)
        // A view on an anchor is kept with it, under the one key: the anchor claims it, and the view it holds goes with it.
        if !isABars, !isAnEntry, placer == nil, let scope = identityScopes.last, let key = written.identity?.written,
           key != matching.anchored, scope.reserves(key) || scope.parkedReservations.contains(key) {
            guard scope.reserves(key) else { return nil }
            let old = scope.previous[key]
            if let depth = scope.parkingDepth {
                if standing.count == depth { scope.parkedReservations = old?.reservations ?? [] }
                else if old?.parent.contains(standing[depth]) != true { return nil }
            }
            guard scope.claim(key) else { return nil }
            let id = old?.rendered.id ?? .numbered(allocateElementId())
            matching.claimed.insert(id)
            // A parent made anew, under its old name too, holds nothing of what stood in the one before.
            let moved = old.map { inANewParent || $0.parent != standing } ?? false
            let work = ElementWork(id: id, rendered: old?.rendered, node: written, forced: moved,
                                   atPageRoot: atPageRoot, pagePlacer: placer, outerScene: scene, start: 0)
            work.movedWithinScope = moved
            work.reservedKey = key
            return work
        }
        let next = identified(written, at: index, by: matching, under: parent)
        return ElementWork(id: next.id, rendered: next.match, node: next.node, forced: false,
                           atPageRoot: atPageRoot, pagePlacer: placer, outerScene: scene, start: 0)
    }

    @inline(never)
    private func record(_ child: RenderedNode, from work: ElementWork, in scope: ScopedIdentities,
                        key: AuthoredIdentity, parked: Bool) {
        child.standAsScopeEntry()
        let reservations = scope.parkingDepth == nil ? scope.reserved : scope.previous[key]?.reservations ?? scope.reserved
        if parked, let old = scope.previous[key] {
            scope.current[key] = .init(
                written: old.written, rendered: child, parent: standing, providers: old.providers, reservations: reservations)
        } else {
            scope.current[key] = .init(
                written: work.authored, rendered: child, parent: standing, providers: self.scope, reservations: reservations)
        }
    }

    /// The child `written` at `index` as the walk goes on with it: its identity - its own, its builder path's, its
    /// position's - and the rendered element it continues, matched by `matching`.
    @inline(never)
    func identified(
        _ written: Node, at index: Int, by matching: ChildMatching, under holder: ElementID
    ) -> (id: ElementID, match: RenderedNode?, node: Node) {
        // A repeated identity takes a stable variant: the value and its occurrence.
        // Design: docs/design/core/identity-and-diffing.md#repeated-ids
        var childNode = written
        if let identity = childNode.identity {
            let occurrence = matching.identitiesSeen[identity, default: 0]
            matching.identitiesSeen[identity] = occurrence + 1

            if occurrence > 0 {
                childNode.identity = AuthoredIdentity(AnyHashable(RepeatedIdentity(identity: identity, occurrence: occurrence)))
                Self.sayRepeated(identity)
            }
        }

        // Position counts the anonymous alone: a named sibling put in or taken out by hand shifts none of them.
        // Design: docs/design/core/identity-and-diffing.md#keys
        let anonymous = childNode.key == nil && childNode.identity == nil
        let match = self.match(
            childNode,
            at: anonymous ? matching.unkeyedSoFar : index,
            rendered: matching.unkeyed,
            byIdentity: matching.byIdentity,
            byKey: matching.byKey,
            claimed: matching.claimed)

        if anonymous {
            matching.unkeyedSoFar += 1
        }

        if let match = match {
            matching.claimed.insert(match.id)
        }

        var id = match?.id ?? identity(for: childNode)

        // A backstop for a variant that still collided, which it should not.
        if matching.used.contains(id) {
            id = .numbered(allocateElementId())
        }

        matching.used.insert(id)
        // One of an authored identity that is no name is born: it may come back as one that left this holder.
        if match == nil, let identity = childNode.identity, case .numbered = id {
            departures.born(id, of: identity, under: holder)
        }
        return (id, match, childNode)
    }

    /// The children walked, said to the host: the last render's that were not continued forgotten, and the
    /// arrangement sent only when it changed.
    @inline(never)
    private func arranged(
        _ children: [RenderedNode], _ patches: [HostPatch], after matching: ChildMatching, into patch: inout HostPatch
    ) {
        for child in matching.rendered where !matching.claimed.contains(child.id) {
            if let identity = child.identity, case .numbered = child.id, child.properties[.transition] != nil {
                departures.left(child.id, of: identity, from: patch.id)
            }
            forget(child)
        }

        if describeAll || children.map(\.id) != matching.rendered.map(\.id) {
            if !describeAll, !readsChanged {
                let read = { (nodes: [RenderedNode]) in nodes.filter(\.hasShownReadings).map(\.id) }
                readsChanged = read(children) != read(matching.rendered)
            }
            patch.children = .arranged(patches)
        } else {
            let changed = patches.filter { !$0.isEmpty }
            patch.children = changed.isEmpty ? .unchanged : .changed(changed)
        }
    }

    /// The rendered element a node continues: by the author's `.id()`, then by the
    /// builder path, then by position - three ways that never meet.
    /// Design: docs/design/core/identity-and-diffing.md#keys
    private func match(
        _ node: Node,
        at index: Int,
        rendered: [RenderedNode],
        byIdentity: [AuthoredIdentity: RenderedNode],
        byKey: [PathNumber: RenderedNode],
        claimed: Set<ElementID>
    ) -> RenderedNode? {
        if let identity = node.identity {
            let match = byIdentity[identity]
            return match.flatMap { claimed.contains($0.id) ? nil : $0 }
        }

        if let key = node.key {
            let match = byKey[key]
            return match.flatMap {
                claimed.contains($0.id) || $0.identity != nil ? nil : $0
            }
        }

        guard index < rendered.count else { return nil }

        let candidate = rendered[index]

        guard candidate.identity == nil, case .numbered = candidate.id, !claimed.contains(candidate.id) else {
            return nil
        }

        return candidate
    }

    /// Says a repeated identity once: one value written twice among siblings.
    /// Design: docs/design/core/identity-and-diffing.md#repeated-ids
    static func sayRepeated(_ identity: AuthoredIdentity) {
        complain("two siblings share the identity \"\(Node.described(identity.written))\": the second is told apart by where "
            + "it stands, not by what it is; give each its own (`id:`).", code: .repeatedIdentity)
    }
}

/// The last render's children as this render's are matched against them - by the author's `.id()`, by the builder
/// path, by position - and what the matching has claimed and used so far, behind a reference the walk's frame holds.
/// Design: docs/design/core/identity-and-diffing.md#the-walks-stack
@MainActor
final class ChildMatching {
    let rendered: [RenderedNode]
    var byIdentity: [AuthoredIdentity: RenderedNode] = [:]
    var byKey: [PathNumber: RenderedNode] = [:]

    /// Nodes put in by hand with no identity of their own, matched by position among themselves.
    let unkeyed: [RenderedNode]

    /// Whether they are the items of a bar's group.
    let isABarsGroup: Bool

    /// Whether they are the entries of a list, its items, headers and footers.
    let isAList: Bool

    /// The identity the view under an anchor was given, where they are that anchor's children.
    let anchored: AuthoredIdentity?

    var claimed: Set<ElementID> = []
    var used: Set<ElementID> = []
    var unkeyedSoFar = 0
    var identitiesSeen: [AuthoredIdentity: Int] = [:]

    init(_ rendered: [RenderedNode], under parent: NodeType, known identity: AuthoredIdentity?) {
        self.rendered = rendered
        isABarsGroup = parent == .toolbarGroup
        isAList = parent == .itemsView
        anchored = parent == .anchor ? identity?.written : nil
        unkeyed = rendered.filter {
            $0.key == nil && $0.identity == nil && (parent != .splitView || $0.type != .splitDivider)
        }
        for child in rendered {
            if let identity = child.identity, byIdentity[identity] == nil {
                byIdentity[identity] = child
            }

            // First wins, so two elements claiming one path behave like a repeated `.id()`.
            if let key = child.key, byKey[key] == nil {
                byKey[key] = child
            }
        }
    }
}

/// An identity written again among its siblings: the value and which time - stable every render, and never equal to
/// a value an author writes.
/// Design: docs/design/core/identity-and-diffing.md#repeated-ids
struct RepeatedIdentity: Hashable, CustomStringConvertible {
    let identity: AuthoredIdentity
    let occurrence: Int

    var description: String { "\(String(describing: identity.value.base))\u{1D}\(occurrence)" }
}
