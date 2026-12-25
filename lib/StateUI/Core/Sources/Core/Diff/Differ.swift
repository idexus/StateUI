// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The differ: what a render built, walked against the tree the host holds, with
// only the differences packed into a `HostPatch`. Element ids and handler ids
// are allocated here, because both outlive the tree that made them.
// Design: docs/design/core/identity-and-diffing.md#keys

/// Walks the authored tree against the rendered one and produces the message.
/// Design: docs/design/core/identity-and-diffing.md#what-a-walk-keeps
@MainActor
final class Differ {
    /// The next element id. Never reset, not even by a resync.
    /// Design: docs/design/core/identity-and-diffing.md#ids-are-never-reused
    private var nextElementId = 1

    let menuKeys = MenuKeys()

    /// What left its holder and may come back.
    var departures = Departures()

    /// Whether the properties some element reads of what it shows changed in this walk: the host is told the
    /// whole set again.
    var readsChanged = false

    /// The next handler id, under the same rule.
    private var nextHandlerId = 1

    /// Whether this walk describes every element in full, for a resync.
    /// Design: docs/design/core/identity-and-diffing.md#a-resync-keeps-matching
    var describeAll = false

    /// The style sheet this walk resolves every element against.
    private(set) var styles: StyleSheet?

    /// How a changed value animates where its element says nothing else: the application's law, the standard one where it says none.
    /// Every state shown hears it turn, the view showing it carried or not.
    /// Design: docs/design/core/channels.md#which-motion
    var law: MotionLaw = .standard {
        didSet {
            if law.kind == .inherited { law = .standard }
            guard law != oldValue else { return }
            for find in Renderer.shared.states.values {
                if let state = find(), state.consumers > 0 { state.inherited = law }
            }
        }
    }

    /// Whether the sheet moved at the top of this walk, which carries no view.
    /// Design: docs/design/core/identity-and-diffing.md#what-a-carry-cannot-see
    private(set) var stylesMoved = false

    /// Whether this walk builds every composed view: `setNeedsRender()` named nothing StateUI tracks.
    /// Design: docs/design/core/identity-and-diffing.md#what-a-carry-cannot-see
    private(set) var buildsEveryView = false

    /// The states written since the tree the host holds was built.
    private(set) var changed: Set<ObjectIdentifier> = []

    /// The changed states themselves, for `debugInfo()` and an inspector to name
    /// (Element+DebugInfo.swift).
    var written: [ObjectIdentifier: AnyObject] = [:]

    /// Whether the element described next is the view a page shows, whose page values the page takes.
    var describesPageRoot = false

    /// The element standing the element described next where a page stands - a window, an arrangement, a sheet -
    /// through any anchor between them; nil where no page stands.
    var describesPagePlacer: NodeType?

    /// The handlers this walk found to run - `.onChanged`, `.onCreated` and
    /// `.onControlStateChanged` - in the order reached.
    /// Design: docs/design/core/render.md#handlers-in-the-message
    var found: [FoundHandler] = []

    /// The `.onDestroying` handlers of what this walk let go, innermost first.
    private var leaving: [EventHandler] = []

    /// The states whose consumers this walk changed, for their channels to be settled once it is done.
    /// Design: docs/design/core/channels.md#a-channels-life
    private var touched: [CarriedImage] = []

    /// The handles this walk pinned or unpinned, each to say once it is done where it stands on several views.
    var repinned: [ControlAddress] = []

    /// The environments in scope where the walk stands, nearest last.
    var scope: [(key: ObjectIdentifier, object: AnyObject)] = []

    /// The composed views whose bodies the walk is inside, outermost first.
    var bodies: [String] = []

    /// The elements the walk is inside, outermost first (Differ+Element.swift).
    var standing: [ElementID] = []
    var identityScopes: [ScopedIdentities] = []

    /// Where each `@Environment` slot met this walk last stood, built or kept, and what it resolved to there.
    /// Design: docs/design/core/identity-and-diffing.md#one-value-in-two-places
    var placed: [ObjectIdentifier: (place: [ElementID], object: ObjectIdentifier?)] = [:]

    /// What each element holding the one walked says of its enablement, outermost first - those that say any.
    /// Design: docs/design/views/styles.md#which-state-a-control-is-in
    var enablements: [Enablement] = []

    /// The controls whose content holds the element walked, outermost first, and the one whose content's slot the
    /// walk comes to next.
    /// Design: docs/design/views/controls.md#a-part-in-its-controls-state
    var owners: [ControlOwner] = []
    var pendingContent: ControlOwner?

    /// What every live element's events run, and their runs, kept between renders.
    /// Design: docs/design/core/identity-and-diffing.md#handlers-and-their-ids
    var handlers: [Int: EventHandlers] = [:]

    /// The two phases of each page listening for its disappearing, by their handler ids: the page, and whether the
    /// phase is its appearing.
    private var pagePhases: [Int: (page: ElementID, appears: Bool)] = [:]

    /// The pages the host told they appeared and not yet that they disappeared.
    private var shownPages: Set<ElementID> = []

    /// The scene the walk is inside; `OpenScenes.building` follows it.
    var scene: OpenScene? {
        didSet { OpenScenes.shared.building = scene }
    }

    /// Reconciles the tree just built against the one the host holds. `describeAll`
    /// makes the patch complete while matching stays as it always is; a nil
    /// `rendered` is only for a first render.
    func reconcile(
        _ rendered: RenderedNode?,
        with tree: Node,
        styles: StyleSheet? = nil,
        describeAll: Bool = false,
        changed: Set<ObjectIdentifier> = [],
        buildsEveryView: Bool = false
    ) -> (node: RenderedNode, patch: HostPatch) {
        menuKeys.prune()
        self.describeAll = describeAll
        self.buildsEveryView = buildsEveryView
        self.changed = changed
        stylesMoved = !StyleSheet.same(styles, self.styles)
        self.styles = styles
        seedScope()

        let previous = rendered?.identity == tree.identity ? rendered : nil
        let id = previous?.id ?? identity(for: tree)

        if let rendered = rendered, previous == nil {
            forget(rendered)
        }

        let walked = element(id: id, rendered: previous, node: tree)
        endWalk()
        return walked
    }

    /// The clean walk: no fresh tree, and exactly the elements whose reads intersect
    /// `changed` are built again. Sound only when every cause named its state.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    func revisit(
        _ rendered: RenderedNode,
        changed: Set<ObjectIdentifier>
    ) -> (node: RenderedNode, patch: HostPatch) {
        menuKeys.prune()
        describeAll = false
        buildsEveryView = false
        self.changed = changed
        stylesMoved = false
        seedScope()

        let walked = revisit(rendered)
        endWalk()
        return walked
    }

    /// Every walk ends here, and the last tree going: what the walk noted of states, handles and declarations is settled
    /// once it is done, and let go of.
    /// Design: docs/design/core/render.md#ending-a-walk
    private func endWalk() {
        settleChannels()
        settleControls()
        Renderer.shared.motionDeclarations.settle()
        Renderer.shared.transitionNumbers.prune()
    }

    /// A state this element shows: a consumer more, settled once the walk is done.
    func tie(_ state: CarriedImage) {
        state.consumers += 1
        touched.append(state)
    }

    /// A state this element no longer shows: a consumer fewer, and its answer for `.inherited` gone with it.
    func untie(_ number: Int32, from id: ElementID) {
        guard let state = Renderer.shared.storage(of: number) else { return }

        state.consumers -= 1
        touched.append(state)
    }

    /// The last tree goes, no walk after it.
    /// Design: docs/design/core/render.md#ending-an-application
    func release(_ root: RenderedNode) {
        forget(root)
        endWalk()
    }

    /// Settles the channels of the states whose consumers the walk changed, once it is done - never while one
    /// element lets a state go and another takes it in the same walk. A first consumer opens a channel of a new
    /// generation; the last one gone closes it: the value stands at its destination, still, its sample goes, and
    /// whoever waits on a movement of it hears `.detached` - the host's channel went with the consumer and
    /// answers nobody.
    /// Design: docs/design/core/channels.md#a-channels-life
    private func settleChannels() {
        let changed = touched
        touched = []
        var settled = Set<ObjectIdentifier>()

        for state in changed where settled.insert(ObjectIdentifier(state)).inserted {
            if state.settleChannel() { state.detachRun() }
        }
    }

    /// One kept element: built again from its placeholder when its reads moved - from the outermost of its views
    /// whose own body read what moved, those outside it standing as they were - or when it stands refused, to ask
    /// again; else its views stand, their slots placed as they were, from the first one refused this walk built
    /// again, which refuses it; walked for changed descendants.
    /// Design: docs/design/core/identity-and-diffing.md#the-clean-walk
    func revisit(
        _ rendered: RenderedNode,
        walking: Bool = true,
        standingAlready: Bool = false
    ) -> (node: RenderedNode, patch: HostPatch) {
        if !standingAlready, let scoped = identityScopes.last, let key = rendered.identity?.written,
           let old = scoped.previous[key], old.rendered === rendered, scoped.reserves(key) {
            _ = scoped.claim(key)
            var result = continuing(rendered) { revisitContents(rendered, walking: walking, standingAlready: false) }
            // Made anew where it stands, it is kept as the one before was.
            if result.patch.replace { result.patch.scopedIdentity = true }
            result.node.standAsScopeEntry()
            scoped.current[key] = .init(
                written: old.written, rendered: result.node, parent: standing, providers: scope, reservations: scoped.reservations(below: key))
            return result
        }
        return continuing(rendered) { revisitContents(rendered, walking: walking, standingAlready: standingAlready) }
    }

    /// `rendered` walked by `walk`, and continued where it is a page whose view says something else of it once the
    /// walk returned (`continuedPage`) - the same on every road a walk enters an element by.
    private func continuing(
        _ rendered: RenderedNode, _ walk: () -> (node: RenderedNode, patch: HostPatch)
    ) -> (node: RenderedNode, patch: HostPatch) {
        let said = rendered.type == .page ? rendered.children.first?.pageValues : nil
        let result = walk()
        guard result.node === rendered, rendered.type == .page, rendered.children.first?.pageValues !== said else {
            return result
        }
        return continuedPage(rendered, walked: result.patch)
    }

    /// A page whose view says something else of it once a walk returned from its content: described again from its
    /// placeholder with the children the walk left, as they stand - its members compared, its content walked once.
    /// Design: docs/design/views/pages.md#what-a-view-says-of-its-page
    private func continuedPage(_ page: RenderedNode, walked: HostPatch) -> (node: RenderedNode, patch: HostPatch) {
        guard let placeholder = page.placeholder else { return (page, walked) }
        let work = ElementWork(
            id: page.id, rendered: page, node: placeholder, forced: true, atPageRoot: page.atPageRoot,
            pagePlacer: page.pagePlacer, outerScene: scene, start: 0)
        var holder = HostPatch(id: page.id, type: page.type)
        holder.children = walked.children
        work.described = (page.children, holder)
        return element(work)
    }

    /// A kept element built again from its placeholder, where a walk builds it: a scope's holder, an element whose
    /// reads moved, a refused one, one whose slots the placing refuses now; nil for one that stands. Its placeholder
    /// is taken only to build from, and its place is spelled only where it holds a slot to place.
    @inline(never)
    private func rebuilt(_ rendered: RenderedNode, standingAlready: Bool) -> (node: RenderedNode, patch: HostPatch)? {
        guard rendered.placeholder != nil else { return nil }
        if rendered.scopedEntries != nil, let placeholder = rendered.placeholder {
            return element(id: rendered.id, rendered: rendered, node: placeholder, forced: true,
                           atPageRoot: rendered.atPageRoot, from: Self.start(of: rendered, changed: changed))
        }
        let moved = !rendered.reads.isDisjoint(with: changed)
        let from = moved ? Self.start(of: rendered, changed: changed)
            : rendered.refused ? 0
            : rendered.holdsSlots ? stand(rendered.views[...], at: standingAlready ? standing : standing + [rendered.id])
            : rendered.views.count

        guard moved || rendered.refused || from < rendered.views.count, let placeholder = rendered.placeholder else {
            return nil
        }
        return element(
            id: rendered.id, rendered: rendered, node: placeholder, forced: true, atPageRoot: rendered.atPageRoot,
            pagePlacer: rendered.pagePlacer, from: from)
    }

    private func revisitContents(_ rendered: RenderedNode, walking: Bool, standingAlready: Bool)
        -> (node: RenderedNode, patch: HostPatch) {
        Renderer.shared.visited += 1
        if let built = rebuilt(rendered, standingAlready: standingAlready) { return built }

        // Its key on the walk's stack while it stands here, unless the caller pushed it (the carried road).
        if !standingAlready { standing.append(rendered.id) }
        defer { if !standingAlready { standing.removeLast() } }

        // A composed view walked past is written down only as the path to something
        // built below it, and not for a view just carried.
        let walked = walking && Inspection.recording && !rendered.views.isEmpty
            && Inspection.enter(rendered.views[0].type.name, .walked, element: rendered.id)
        defer { if walked { Inspection.leave() } }

        // And the scene it is in, whose record the kept state below is claimed from.
        let outer = scene
        if rendered.type == .scene, scene == nil, case .named(let name) = rendered.id {
            scene = OpenScenes.shared.openScene(key: name)
        }
        defer { scene = outer }

        var patch = HostPatch(id: rendered.id, type: rendered.type)

        // What this element provided stays in scope while its children are walked, and what it says of its
        // enablement holds for them.
        scope.append(contentsOf: rendered.provided)
        defer { scope.removeLast(rendered.provided.count) }
        if let enablement = rendered.enablement { enablements.append(enablement) }
        defer { if rendered.enablement != nil { enablements.removeLast() } }
        if let owner = rendered.contentOwner { owners.append(owner) }
        defer { if rendered.contentOwner != nil { owners.removeLast() } }

        var changedChildren: [HostPatch] = []
        var entered = false

        // A child nothing at or below reads the changes, holding nothing every walk visits, stands as it is.
        for index in rendered.children.indices {
            let child = rendered.children[index]
            if child.rests(for: changed) { continue }
            entered = true
            let said = child.pageValues
            let (node, childPatch) = revisit(child)
            if node !== child { rendered.children[index] = node }
            // Its content says something else of the page: what it forwards is worked out again, for its parent.
            if index == 0, node.pageValues !== said, rendered.atPageRoot {
                rendered.pageValues = Self.forwardedPageValues(of: rendered, content: node)
            }

            if !childPatch.isEmpty {
                changedChildren.append(childPatch)
            }
        }

        // What stands below it may read other states now: it says so again, as every element above it does.
        if entered { rendered.summarize() }

        if !changedChildren.isEmpty {
            patch.children = .changed(changedChildren)
            if let sizes = rendered.splitSizes,
               // An anchor's patch holds its view's: what it says of the length is read off the view.
               changedChildren.contains(where: { $0.type == .anchor || $0.properties[.splitLength] != nil
                   || $0.clearedProperties.contains(.splitLength) || $0.replace }) {
                let panels = rendered.children.filter { $0.type != .splitDivider && !NodeType.slotTypes.contains($0.type) }
                let axis = rendered.properties[SplitViewContract.orientation.token].flatMap(Orientation.init(memberValue:)) ?? .horizontal
                sizes.reconcile(panels, orientation: axis)
                let old = rendered.properties[.adjustments]
                sizes.describe(in: &rendered.properties, previously: old, into: &patch)
            }
        }

        return (rendered, patch)
    }

    /// What an element's event runs, or nothing if the id is unknown.
    func handler(_ id: Int) -> EventHandlers? {
        handlers[id]
    }

    /// The host told the event under `handlerId`: a page appearing stands shown, one disappearing no longer.
    /// Design: docs/design/host/pages.md#a-page-that-leaves-the-tree
    func heard(_ handlerId: Int) {
        guard let phase = pagePhases[handlerId] else { return }
        if phase.appears { shownPages.insert(phase.page) } else { shownPages.remove(phase.page) }
    }

    /// Lets go of the phase held under `handlerId`, which its page no longer hears.
    func forgetPhase(_ handlerId: Int) {
        pagePhases.removeValue(forKey: handlerId)
    }

    /// Keeps the two phases of page `id` that tell whether it stands shown, under the ids its `events` hold them by.
    func keepPhases(of id: ElementID, _ events: [EventKey: Int]) {
        guard let appearing = events[.appearing], let disappearing = events[.disappearing] else { return }
        pagePhases[appearing] = (id, true)
        pagePhases[disappearing] = (id, false)
    }

    /// The handlers the last walk found - what left first, then the rest - taken so
    /// each runs once.
    func takeFoundHandlers() -> [FoundHandler] {
        let taken = leaving.map { FoundHandler(run: $0, owner: nil) } + found
        leaving.removeAll(keepingCapacity: true)
        found.removeAll(keepingCapacity: true)
        return taken
    }

    /// A surviving surface can lose its drop or change its owner without leaving the tree.
    func replaceDrop(_ old: LocalDropOwner?, with new: LocalDropOwner?) {
        guard let old, old.area != new?.area || old.previews != new?.previews else { return }
        leaving.append(old.end)
    }

    /// Drops the handlers and engines of an element that left the tree, and of
    /// everything under it, and books its `.onDestroying` - a page standing
    /// shown its `.onDisappearing` first.
    func forget(_ node: RenderedNode, replacing: Bool = false) {
        if !replacing, identityScopes.contains(where: { $0.keeps(node) }) { return }
        if !node.shown.isEmpty { readsChanged = true }
        for reading in node.shown { reading.end() }
        if shownPages.remove(node.id) != nil, let id = node.events[.disappearing], let registration = handlers[id] {
            // Heard as a host tells a phase: carrying nothing, whatever the event that left it carried.
            leaving.append(contentsOf: registration.handlers.map { handler in
                let run = handler.run
                return { @MainActor in
                    EventBuffer.current = []
                    try await run()
                }
            })
        }
        for id in node.events.values { pagePhases[id] = nil }

        for (_, id) in node.events.sorted(by: { $0.key < $1.key }) {
            handlers.removeValue(forKey: id)?.orphan()
        }
        node.runs.orphan()
        Renderer.shared.motionDeclarations.retract(ObjectIdentifier(node.runs))

        // Its engines: nothing is left to ask for their frames.
        for id in node.engines {
            Renderer.shared.disarm(id)
        }

        // Its ties: the states it showed, and those whose channel it followed, have a consumer fewer.
        for entry in node.driven.values {
            untie(entry.state, from: node.id)
        }
        for entry in node.consumed {
            untie(entry.state, from: node.id)
        }

        // Its conversions: the graph works them out for one wearer fewer.
        node.conversions.forEach(Renderer.shared.board.conversions.unwear)

        unpin(node)

        departures.forget(node.id)
        for worn in [node.properties[.transitionID]?.int, node.properties[.transitionScope]?.int].compactMap({ $0 }) {
            Renderer.shared.transitionNumbers.unwear(worn)
        }

        for child in node.children {
            forget(child)
        }

        // Its `.onDestroying`, once its subtree's is booked - innermost first.
        replaceDrop(node.localDrop, with: nil)
        leaving.append(contentsOf: node.destroying)
    }

    /// Starts a walk's scope with the standard providers, so any view resolves them and an app's own
    /// `.environment()` below is nearer (StandardEnvironment.swift); forgets where the last walk placed its slots.
    private func seedScope() {
        scope.removeAll(keepingCapacity: true)
        scope.append(contentsOf: StandardEnvironment.scope)
        placed.removeAll(keepingCapacity: true)
    }

    // MARK: - Identity

    /// A literal string keeps its name; every other element gets a fresh number.
    func identity(for node: Node) -> ElementID {
        if let name = node.identity?.value.base as? String { return .named(name) }
        return .numbered(allocateElementId())
    }

    /// The next element id. Never reused.
    func allocateElementId() -> Int {
        let id = nextElementId
        nextElementId += 1
        return id
    }

    /// The next handler id. Never reused.
    func allocateHandlerId() -> Int {
        let id = nextHandlerId
        nextHandlerId += 1
        return id
    }
}
