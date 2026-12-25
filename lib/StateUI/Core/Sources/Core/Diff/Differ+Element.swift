// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// One element reconciled: its composed views carried or built, its properties,
// events, engines and driven states compared, and the patch that says so.
// Design: docs/design/core/identity-and-diffing.md#carrying-a-view

extension Differ {

    /// Reconciles one element and returns it as it now stands, with the patch that
    /// gets the host there: a composed view carried whole, an element replaced, an
    /// element changed, or one unchanged whose empty patch its parent drops.
    ///
    /// The walk goes down the tree through this frame, kept small: the element's work is done in steps that
    /// return before its children are walked.
    /// Design: docs/design/core/identity-and-diffing.md#the-walks-stack
    func element(
        id: ElementID,
        rendered: RenderedNode?,
        node: Node,
        forced: Bool = false,
        atPageRoot: Bool? = nil,
        pagePlacer: NodeType?? = nil,
        from start: Int = 0
    ) -> (node: RenderedNode, patch: HostPatch) {
        element(ElementWork(
            id: id, rendered: rendered, node: node, forced: forced,
            atPageRoot: atPageRoot ?? describesPageRoot, pagePlacer: pagePlacer ?? describesPagePlacer,
            outerScene: scene, start: start))
    }

    @inline(never)
    func element(_ work: ElementWork) -> (node: RenderedNode, patch: HostPatch) {
        (describesPageRoot, describesPagePlacer) = (false, nil)
        standing.append(work.id)

        // What the element entered - the environments provided, the views, its scene, an inspector's frame - is
        // left once it and its subtree are done.
        defer {
            if work.scoped != nil { identityScopes.removeLast() }
            standing.removeLast()
            scene = work.outerScene
            bodies.removeLast(work.entered)
            scope.removeLast(work.pushed)
            if work.holdsEnablement { enablements.removeLast() }
            if work.enteredContent { owners.removeLast() }
            if work.pendsContent { pendingContent = nil }
            if work.inspected { Inspection.leave() }
        }

        if let carried = expand(work) { return carried }
        prepareOwn(work)
        prepareScope(work)
        if let described = describedChildren(work) { return finish(work, children: described) }

        describesPageRoot = standsAPageRootsView(work)
        let children = reconcileChildren(
            of: work.previous, node: work.node, into: &work.patch, pagePlacer: work.pagePlacer, splitSizes: work.splitSizes)
        return finishChildren(work, children: children)
    }

    @inline(never)
    private func prepareScope(_ work: ElementWork) {
        if let keys = work.node.identityKeys {
            let scope = ScopedIdentities(keys: keys, before: work.previous)
            work.scoped = scope
            identityScopes.append(scope)
            // Its parking place is walked last: what is written on the scope itself, an overlay or a sheet, claims first.
            if let index = work.node.children.firstIndex(where: \.parksScopedViews), index < work.node.children.count - 1 {
                work.node.children.append(work.node.children.remove(at: index))
            }
        }
        if work.node.parksScopedViews, let scope = identityScopes.last {
            scope.parkingDepth = standing.count
            work.node.children = scope.parked
        }
    }

    @inline(never)
    private func finishChildren(_ work: ElementWork, children: [RenderedNode]) -> (node: RenderedNode, patch: HostPatch) {
        if let sizes = work.splitSizes {
            sizes.describe(in: &work.node.properties, previously: work.previous?.properties[.adjustments], into: &work.patch)
        }
        describesPageRoot = false
        return finish(work, children: children)
    }

    /// The element's own steps before its children: a page's view described, a split's room prepared, its own
    /// members compared, its enablement entered - in a frame of their own, gone before the children are walked.
    @inline(never)
    private func prepareOwn(_ work: ElementWork) {
        if work.node.type == .page { describePage(work) }
        if work.node.type == .splitView { prepareSplit(work) }
        prepare(work)
        enterEnablement(work)
    }

    /// The children a page described already, put on its patch; nil where they are still to walk.
    @inline(never)
    private func describedChildren(_ work: ElementWork) -> [RenderedNode]? {
        guard let described = work.described else { return nil }
        work.patch.children = described.patch.children
        return described.children
    }

    /// Whether the element is an anchor at a page's root, whose view stands for the page: an anchor at a page's root
    /// is no view of the page, the view it holds is.
    /// Design: docs/design/core/identity-and-diffing.md#a-views-anchor
    @inline(never)
    private func standsAPageRootsView(_ work: ElementWork) -> Bool {
        work.atPageRoot && (work.node.type == .anchor || work.node.wrapsPageContent)
    }

    /// What the element says of its enablement, put on the walk for everything it holds - in a frame of its own,
    /// gone before its children are walked.
    @inline(never)
    private func enterEnablement(_ work: ElementWork) {
        work.enablement = Enablement(work.node)
        if let enablement = work.enablement { enablements.append(enablement) }
        if let owner = work.contentOwner {
            owners.append(owner)
            work.enteredContent = true
        }
    }

    /// The element's composed views unwrapped, outermost first, until a real node comes out - each keeping its state
    /// and built, or the outermost carried whole - and that node's own content run: the carried element, or nil for
    /// one the steps go on with.
    @inline(never)
    private func expand(_ work: ElementWork) -> (node: RenderedNode, patch: HostPatch)? {
        let (id, rendered, forced) = (work.id, work.rendered, work.forced)
        var node = work.node

        // What `.environment()` provided here joins the scope before anything below
        // resolves; the count is kept for the clean walk.
        work.pushed = node.environments.count
        scope.append(contentsOf: node.environments)

        if work.start > 0, let rendered { node = standOutside(work, rendered, through: work.start) }

        // Unwraps nested placeholders, outermost first, until a real node comes out.
        while true {
            // A composed view: the same key holding the same kind of view keeps its state,
            // adopted before the body reads it.
            // Design: docs/design/core/identity-and-diffing.md#state-survives-a-rebuild
            if let stateful = node.composed {
                let step = work.views.count

                if let record = stateful.scene, scene == nil {
                    scene = record
                }

                // A view lying byte for byte as its predecessor holds what that held: its walk is the
                // predecessor's, its boxes already the ones kept.
                // Design: docs/design/core/identity-and-diffing.md#a-view-built-as-it-was
                // Every view outside it the same, from the same branch: another branch is another view.
                if let rendered = rendered,
                    step < rendered.views.count,
                    rendered.views[step].type == stateful.viewType,
                    Self.sameKinds(Array(rendered.views.prefix(step)), Array(work.views.prefix(step))),
                    !stateful.walk.takes(rendered.views[step].walk) {
                    // By path, not by position.
                    // Design: docs/design/core/identity-and-diffing.md#paths-pair-state
                    var kept: [PathNumber: StateBox] = [:]

                    for (path, box) in rendered.views[step].boxes where kept[path] == nil {
                        kept[path] = box
                    }

                    for (path, fresh) in stateful.boxes {
                        if let previous = kept[path] {
                            fresh.adopt(from: previous)
                        }
                    }
                }

                // One value standing in two places under different providers would read one of them from both:
                // the second place shows nothing, said once. After the walk is taken, so a view built as it was
                // is walked by no mirror for this.
                // Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
                let slots = resolution(of: stateful)
                guard place(slots, at: standing) else {
                    complain(refusal(of: stateful))
                    work.refused = true
                    node = Node(contract: AnchorContract.self)
                    break
                }

                // A state met for the first time is named by its property: the walk's paths spelled
                // once, for the new storages alone.
                // Design: docs/design/core/identity-and-diffing.md#a-path-is-a-number
                if stateful.boxes.contains(where: { !$0.box.isNamed }) {
                    let names = stateful.walk.names
                    for (path, box) in stateful.boxes where !box.isNamed { box.named(names[path] ?? "") }
                }

                // A state a scene keeps takes the scene's storage for its key, before the body
                // reads it (OpenScene.swift).
                if let record = scene {
                    for (_, box) in stateful.boxes {
                        (box as? SceneClaiming)?.claimScene(record)
                    }
                }

                work.views.append((
                    type: stateful.viewType, walk: stateful.walk, boxes: stateful.boxes, inputs: stateful.inputs,
                    slots: slots, branch: nil, placeholder: node, reads: [], derived: []))

                // Slots resolve against everything provided so far, before the body builds.
                stateful.resolve(from: scope)

                // A composed view built with the same inputs that read nothing that moved is
                // carried whole; decided on the outermost view alone.
                // Design: docs/design/core/identity-and-diffing.md#carrying-a-view
                if step == 0 {
                    work.seen = snapshot()
                    work.branch = enablements.compactMap(\.key) + owners.compactMap(\.key)

                    if let rendered = rendered, identityScopes.last?.keysChanged != true, rendered.scopedEntries == nil, !forced, !describeAll, !stylesMoved, !buildsEveryView,
                        let kept = rendered.views.first,
                        kept.type == stateful.viewType,
                        rendered.seen == work.seen,
                        rendered.branch == work.branch,
                        let wrote = rendered.placeholder,
                        node.sameWriting(as: wrote),
                        identityScopes.last?.wouldRepeat(in: rendered) != true,
                        Input.same(stateful.inputs, kept.inputs) {
                        if rendered.reads.isDisjoint(with: changed) {
                            if Inspection.recording {
                                work.inspected = Inspection.enter(
                                    stateful.viewType.name, .carried, element: id)
                            }

                            return carry(rendered, written: node)
                        }

                        // What moved was read by a view inside alone: the walk goes on from it.
                        let start = Self.start(of: rendered, changed: changed)
                        if start > 0 {
                            node = standOutside(work, rendered, through: start)
                            continue
                        }
                    }
                }
                if step == work.builtFrom, Inspection.recording {
                    work.inspected = Inspection.enter(
                        stateful.viewType.name,
                        .built(reason(stateful, node: node, rendered: rendered, seen: work.seen)),
                        element: id)
                }

                let built = BuildScope.Frame(
                    view: stateful.viewType.name,
                    builds: work.builds,
                    read: rendered?.reads ?? [],
                    changed: self.changed,
                    written: self.written,
                    everything: describeAll,
                    place: PathNumber(place: standing))

                work.frame = built
                bodies.append(stateful.viewType.name)
                Renderer.shared.built += 1
                work.entered += 1

                var read: Set<ObjectIdentifier> = []
                var made: [AnyObject] = []
                node = ReadScope.collect(into: &read) {
                    DerivationScope.collect(into: &made) {
                        BuildScope.within(built) { stateful.expand(over: node) }
                    }
                }
                work.reads.formUnion(read)
                work.derived += made
                work.views[step].branch = node.branch
                work.views[step].reads = read
                work.views[step].derived = made
                work.pushed += node.environments.count
                scope.append(contentsOf: node.environments)
                continue
            }

            break
        }

        // A control's content holds passive views: one that takes input itself is left out, said once.
        // Design: docs/design/views/controls.md#a-controls-own-content
        if let owner = owners.last, ControlContentRules.takesInput(node) {
            complain(ControlContentRules.leftOut(node, of: owner.type))
            node = Node(contract: AnchorContract.self)
        }

        // An element under composed views that reads a state itself is described again from here alone; so is
        // one whose control states follow what the user does, known once its style is applied.
        // Design: docs/design/core/identity-and-diffing.md#the-clean-walk
        if !work.views.isEmpty {
            work.madeByViews = node
            if !node.describedReads.isEmpty || node.identityKeys != nil { work.expanded = node }
        }

        // What the view says of its page: the page takes it where this is the view it shows, an arrangement standing
        // where a page stands its title and icon; anywhere else it says nothing.
        // Design: docs/design/views/pages.md#what-a-view-says-of-its-page
        work.pageValues = node.pageValues
        node.pageValues = nil
        if let pageValues = work.pageValues, !work.atPageRoot {
            node.takeAsArrangement(pageValues)
        }

        // An arrangement keeps what its contract declares (Differ+Arrangements.swift).
        node.keepingDeclared()

        // A scene written as a node rather than a scene type - a test's own tree.
        if node.type == .scene, scene == nil, case .named(let name) = id {
            scene = OpenScenes.shared.openScene(key: name)
        }

        // The container's own content runs here, inside this element's read scope and
        // build frame: the reader of a state is the closure that read it.
        // Design: docs/design/core/identity-and-diffing.md#containers-run-their-own-content
        let within = work.frame ?? bareFrame(for: rendered, builds: work.builds)
        work.within = within

        // A container built again for what its own closure read: an inspector names the
        // view and the container.
        if Inspection.recording, forced, work.views.isEmpty {
            let owner = Inspection.short(within?.view ?? "a view")

            work.inspected = Inspection.enter(
                "\(owner) › \(node.type.name)",
                .built("for " + names(of: (rendered?.reads ?? []).intersection(changed))),
                element: id)
        }

        let content = node
        work.node = ReadScope.collect(into: &work.reads) {
            let shallow = { () -> Node in
                var made = content
                made.materialize()
                return made
            }

            guard let within else { return shallow() }

            return DerivationScope.collect(into: &work.derived) { BuildScope.within(within, shallow) }
        }
        return nil
    }

    /// What each `@Environment` slot of `stateful` resolves to where the walk stands.
    private func resolution(of composed: Node.Composed) -> [PlacedSlot] {
        composed.slots.map { slot in
            (ObjectIdentifier(slot), scope.last { $0.key == slot.wants }.map { ObjectIdentifier($0.object) })
        }
    }

    /// Marks `slots` as standing at `place` this walk - the keys from the root down to the element - with what each
    /// resolved to, or places none: one of them stood this walk at an element `place` is not inside - so no holder
    /// of the view - resolving to another object.
    /// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
    private func place(_ slots: [PlacedSlot], at place: [ElementID]) -> Bool {
        for (slot, object) in slots {
            if let earlier = placed[slot], !place.starts(with: earlier.place), earlier.object != object {
                return false
            }
        }

        for (slot, object) in slots {
            placed[slot] = (place, object)
        }

        return true
    }

    /// Places the slots of `views`, standing as they were built, in order up to one the placing refuses: how many
    /// stand.
    func stand(_ views: ArraySlice<BuiltView>, at place: [ElementID]) -> Int {
        for (step, view) in views.enumerated() where !self.place(view.slots, at: place) {
            return step
        }

        return views.count
    }

    /// What the library says of a value refused its second place.
    private func refusal(of composed: Node.Composed) -> String {
        let name = Inspection.short(composed.viewType.name)
        return "A \(name) value stands in two places under different environments, so the second shows "
            + "nothing: its @Environment belongs to the place it stands in. Make a value for each place - "
            + "write \(name)() where each stands."
    }

    /// Which of `rendered`'s views a walk for `changed` builds from: the outermost whose own body read what moved; the
    /// innermost, where none did - the content a container runs, the values it wears.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    static func start(of rendered: RenderedNode, changed: Set<ObjectIdentifier>) -> Int {
        if let read = rendered.views.firstIndex(where: { !$0.reads.isDisjoint(with: changed) }) { return read }

        // Only the element read what moved: the walk goes on from the element its views made.
        return rendered.expanded != nil ? rendered.views.count : max(rendered.views.count - 1, 0)
    }

    /// The views of `rendered` outside its view `asked` standing as they were built - their state, their slots as
    /// placed, what they read and made, the environments they provided: the node the walk goes on from, the one
    /// holding that view - or holding the first view whose slots the placing refuses, which the walk refuses.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    private func standOutside(_ work: ElementWork, _ rendered: RenderedNode, through asked: Int) -> Node {
        let start = stand(rendered.views.prefix(asked), at: standing)
        work.views = Array(rendered.views.prefix(start))
        work.seen = rendered.seen
        work.builtFrom = start
        for view in work.views {
            work.reads.formUnion(view.reads)
            work.derived += view.derived
            if let record = view.placeholder.composed?.scene, scene == nil { scene = record }
        }
        // The nodes standing from the outermost view in, the starting one included - the element itself, where the
        // walk starts there.
        let element = start == rendered.views.count ? rendered.expanded : nil
        let standing = rendered.views.dropFirst().prefix(start).map(\.placeholder) + (element.map { [$0] } ?? [])
        for node in standing {
            work.pushed += node.environments.count
            scope.append(contentsOf: node.environments)
        }
        return element ?? rendered.views[start].placeholder
    }

    /// A page describes the view it shows first, and says what that view says of it; it reads none of what the view
    /// read: a write the view's page values follow builds the view again, and the walk returning from it continues
    /// the page (`continuedPage`).
    /// Design: docs/design/views/pages.md#what-a-view-says-of-its-page
    @inline(never)
    private func describePage(_ work: ElementWork) {
        // A page whose content a walk left as it stands takes what that content says now.
        if let described = work.described {
            if let said = described.children.first?.pageValues { work.node.take(said) }
            return
        }
        let rendered = work.rendered
        let reshaped = rendered.map { $0.type != work.node.type || !Self.sameKinds($0.views, work.views) } ?? false
        var holder = HostPatch(id: work.id, type: work.node.type)
        describesPageRoot = true
        let children = reconcileChildren(of: reshaped ? nil : rendered, node: work.node, into: &holder)
        describesPageRoot = false

        if let said = children.first?.pageValues { work.node.take(said) }
        work.described = (children, holder)
    }

    /// The frame a bare container's content runs under: the view the walk is in,
    /// with this element's own count and reads.
    private func bareFrame(for rendered: RenderedNode?, builds: Int) -> BuildScope.Frame? {
        guard let view = bodies.last ?? rendered?.view else { return nil }

        return BuildScope.Frame(
            view: view,
            builds: builds,
            read: rendered?.reads ?? [],
            changed: changed,
            written: written,
            everything: describeAll,
            place: PathNumber(place: standing))
    }

    /// Whether two elements are alike by their composed views: each one's type and the branch its content root
    /// stood in.
    /// Design: docs/design/core/identity-and-diffing.md#another-kind-of-view
    static func sameKinds(_ one: [BuiltView], _ other: [BuiltView]) -> Bool {
        one.count == other.count && zip(one, other).allSatisfy { $0.type == $1.type && $0.branch == $1.branch }
    }

    /// Why a composed view is built rather than carried, in words - the carry's
    /// questions in the carry's order. Asked only while an inspector records.
    private func reason(
        _ composed: Node.Composed,
        node: Node,
        rendered: RenderedNode?,
        seen: [ObjectIdentifier: ObjectIdentifier]
    ) -> String {
        guard let rendered else { return "first time" }

        let causes = rendered.reads.intersection(changed)

        if !causes.isEmpty {
            return "for " + names(of: causes)
        }

        if describeAll {
            return "the whole tree"
        }

        guard let kept = rendered.views.first, kept.type == composed.viewType else {
            return "a different view here"
        }

        if stylesMoved {
            return "the styles moved"
        }

        if buildsEveryView {
            return "a render asked for every view"
        }

        if rendered.seen != seen {
            return "an environment it sees was replaced"
        }

        if let wrote = rendered.placeholder, !node.sameWriting(as: wrote) {
            return "its parent wrote it differently"
        }

        if let input = Input.difference(composed.inputs, kept.inputs, names: composed.walk.names) {
            return "built with a new \(input)"
        }

        return "with its parent"
    }

    /// States by the names their authors gave them, in name order.
    private func names(of states: Set<ObjectIdentifier>) -> String {
        states.map { BuildScope.name(of: written[$0]) }.sorted().joined(separator: ", ")
    }

    /// Keeps `written` under `id`: an id an element keeps keeps its handlers' runs.
    @discardableResult
    func register(_ written: [GatedHandler], under id: Int) -> EventHandlers {
        if let registered = handlers[id] {
            registered.replace(written)
            return registered
        }
        let registered = EventHandlers(written)
        handlers[id] = registered
        return registered
    }

    /// Carries a composed element whose inputs, reads and writing all held: nothing
    /// under it is built, and the handlers the parent wrote on it are taken fresh.
    /// Design: docs/design/core/identity-and-diffing.md#what-the-parent-wrote
    private func carry(
        _ rendered: RenderedNode,
        written node: Node
    ) -> (node: RenderedNode, patch: HostPatch) {
        // Its body's handlers stand first and stay; only the ones the parent wrote last time are taken fresh.
        for (name, written) in node.events {
            if let id = rendered.events[name] {
                let wrote = rendered.placeholder?.events[name]?.count ?? 0
                let own = handlers[id].map { Array($0.handlers.dropLast(wrote)) } ?? []
                register(own + written, under: id)
            }
        }

        // Its `.onDestroying`: its body's last ones, then the parent's, taken fresh; its events' handlers alike.
        rendered.destroying =
            Array(rendered.destroying.dropLast(node.destroying.count)) + node.destroying
        rendered.hostEvents = Array(rendered.hostEvents.dropLast(node.hostEvents.count)) + node.hostEvents
        rendered.runs.listen(to: rendered.hostEvents)

        // The handle its parent pinned on it now, in place of the one it wrote last time.
        pin(
            node.control, rendered.ownControl, inside: rendered.views.dropFirst(), on: rendered.runs,
            type: rendered.type, insteadOf: rendered)
        rendered.placeholder = node

        // Walked for what changed below it, unless nothing there asks this walk for a visit.
        if rendered.rests(for: changed) { return (rendered, HostPatch(id: rendered.id, type: rendered.type)) }
        return revisit(rendered, walking: false, standingAlready: true)
    }

    /// The nearest provided object per type, by identity - what a carry compares.
    private func snapshot() -> [ObjectIdentifier: ObjectIdentifier] {
        var seen: [ObjectIdentifier: ObjectIdentifier] = [:]

        for entry in scope {
            seen[entry.key] = ObjectIdentifier(entry.object)
        }

        return seen
    }
}
