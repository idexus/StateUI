// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Differ {
    /// Registers this element's engines, or hands the ones it has this render's
    /// closures; a different count starts over.
    /// Design: docs/design/core/identity-and-diffing.md#engines-on-an-element
    private func arm(
        _ declared: [EngineDeclaration],
        previous: [Int]?,
        at place: String
    ) -> [Int] {
        // An animator runs as the engine it is armed as; one given what takes no animator stands idle, said once.
        // Design: docs/design/core/channels.md#an-engine-that-animates
        func admitted(_ engine: EngineDeclaration, as id: Int) -> @MainActor (EngineCycle) -> EngineAnswer {
            guard let animator = engine.animates else { return engine.run }
            guard let refused = animator.refused else { return { animator.run(id, $0) } }

            complain("`engine(animating:)` at \(place) \(refused)")
            return { _ in .wait }
        }

        if let previous = previous, previous.count == declared.count {
            var kept = true

            for (id, engine) in zip(previous, declared) {
                kept = Renderer.shared.board.rearm(
                    id, priority: engine.priority, animates: engine.animates != nil, following: engine.follows,
                    with: admitted(engine, as: id)) && kept
            }

            // Unless the board forgot them, as after a session claimed afresh: then they
            // are registered again under fresh numbers, which the element keeps from then on.
            if kept { return previous }
        }

        for id in previous ?? [] {
            Renderer.shared.disarm(id)
        }

        return declared.map { engine in
            let id = allocateHandlerId()
            var entry = EngineEntry(
                id: id,
                priority: engine.priority,
                follows: engine.follows,
                run: admitted(engine, as: id))

            entry.animates = engine.animates != nil
            Renderer.shared.board.arm(entry)

            return id
        }
    }
    /// The element's own description compared with what it last said: its readings, its style, control states
    /// and themed values, its engines, whether it is replaced, and the patch of its properties, motion, watches,
    /// events and driven states - everything but its children.
    @inline(never)
    func prepare(_ work: ElementWork) {
        if let identity = work.identity, [.menu, .menuItem, .menuToggle, .menuPicker, .menuHeading].contains(work.node.type) {
            work.menuKey = menuKeys.key(for: identity)
        }
        let (id, rendered) = (work.id, work.rendered)
        var node = work.node
        defer { work.node = node }
        node.readsWhatItsChildrenShow()

        // What the element reads of a state it was handed - a picker's place, a tab, a stack's pages - read here, so
        // the element is that state's reader, never the body that wrote it.
        // Design: docs/design/core/invalidation.md#an-element-reads-what-it-was-handed
        let reads = node.describedReads
        if !reads.isEmpty {
            node.describedReads = []
            // What the read makes - the source of a field it was handed - the element holds, as a body's is held.
            ReadScope.collect(into: &work.ownReads) {
                DerivationScope.collect(into: &work.derived) {
                    for read in reads { read.run(&node) }
                }
            }
            work.reads.formUnion(work.ownReads)

            if work.placeholder == nil {
                work.placeholder = work.authored
            }
        }

        // The style is applied here, so a host receives every value already on the
        // control (StyleSheet.swift).
        node = styled(node, with: styles)
        node.keepingDeclared()

        // And its control states resolved, the element reading what they follow.
        // Design: docs/design/views/styles.md#which-state-a-control-is-in
        // The hand on a control is that control's: another kind made in its place starts at rest - another type,
        // views of other kinds, a button opening its menu otherwise; what else remakes it is known only once its
        // states are resolved.
        let sameKind = rendered.map {
            $0.type == node.type && Self.sameKinds($0.views, work.views) && $0.menuOpening == node.menuOpening
        } ?? false
        // A control holding content hears what its parts may follow, whether or not it declares a state itself.
        let holdsContent = node.children.contains { $0.type == .controlContent }
        let controlInput = node.declaredStates.isEmpty && !holdsContent ? nil
            : ((sameKind ? rendered?.activity : nil) ?? ControlActivity())
        var heard: [(index: Int, listener: ControlStateListener)] = []
        work.activity = controlInput

        // A part's look in its control's states lies under the states of its own.
        var covered: [PropertyKey] = []
        if node.controlStates.contains(where: { $0.owner != nil }) {
            covered = resolveOwnerStates(&node, reads: &work.reads)
            if work.expanded == nil { work.expanded = work.madeByViews }
            if work.placeholder == nil { work.placeholder = work.authored }
        }

        if let controlInput {
            let parts = holdsContent ? ControlStateRules.followedByParts(drags: node.program(ViewContract.interaction)?.drag != nil) : []
            if node.declaredStates.isEmpty {
                hear(parts, on: &node, activity: controlInput)
            } else {
                (work.controlState, heard, work.covered) = resolveControlStates(
                    &node, activity: controlInput, previous: rendered?.controlState, reads: &work.reads, parts: parts)
                if work.expanded == nil { work.expanded = work.madeByViews }

                if work.placeholder == nil {
                    work.placeholder = work.authored
                }
            }
        }
        work.covered = Set(work.covered).union(covered).sorted()

        // A label saying no picture kept its styles from giving one: to the host it is a control that says none.
        // Design: docs/design/views/styles.md#a-picture-said-as-none
        if node.properties[.icon] == .nothing {
            node.properties[.icon] = nil
            if work.placeholder == nil { work.placeholder = work.authored }
        }
        prepareContent(work, &node, rendered: rendered)

        let canvas = node.type == .canvas ? node.program(CanvasContract.program) : nil
        if let canvas {
            let stamp = ReadScope.collect(into: &work.reads) { canvas.stamp() }
            work.canvas = stamp
            if work.placeholder == nil { work.placeholder = work.authored }
            if let values = canvas.input?(stamp.theme) { node.write(CanvasContract.input, values) }
        }

        // Themed values are picked here, which makes this element the theme's reader.
        // Design: docs/design/core/identity-and-diffing.md#themes
        if node.properties.values.contains(where: \.isThemed) {
            let properties = node.properties
            node.properties = ReadScope.collect(into: &work.reads) {
                properties.mapValues { $0.isThemed ? $0.resolvingTheme() : $0 }
            }

            if work.placeholder == nil {
                work.placeholder = work.authored
            }
        }

        // The conversions whose derived states this element wears, each chain from its first sources, each
        // conversion once, in property order: the graph keeps them up to date while it stands.
        // Design: docs/design/core/channels.md#the-graph-of-destinations
        // A derived state an engine alone consumes or follows is worn too: nothing else would work its destination out.
        let consumers = node.engines.flatMap(\.consumes) + (canvas?.inputs.map(\.channel) ?? [])
        var convertedOnce = Set<ObjectIdentifier>()
        let converting = (node.driven.keys.sorted().compactMap { node.driven[$0]!.conversion }
            + consumers.compactMap { $0.conversion() }
            + node.engines.flatMap(\.converting))
            .flatMap(\.chain)
            .filter { convertedOnce.insert(ObjectIdentifier($0)).inserted }

        // A transition scope with no id makes the view one with nothing, which is said.
        if let scope = node.properties[.transitionScope]?.int, node.properties[.transitionID] == nil {
            complain(Renderer.shared.transitionNumbers.scopeAlone(scope))
        }

        // The values it offers, a number each.
        // Design: docs/design/core/identity-and-diffing.md#a-number-for-each-value
        if let offered = node.valueNumbers {
            let given = offered.given(rendered?.valueNumbers)
            node.properties[offered.key] = given.numbers.memberValue
            work.valueNumbers = given
        }

        // Properties described last render and not now are named for the host to clear.
        // Design: docs/design/core/identity-and-diffing.md#properties-no-longer-described
        let lost = (rendered?.properties.keys.filter { node.properties[$0] == nil } ?? []).sorted()

        // Except those with no host default, which replace the element - as a view of another kind does, a button
        // another kind of control makes (Node+ButtonMenu.swift), a link where a button stood or the reverse, and
        // another value a host makes its control by.
        // Design: docs/design/core/identity-and-diffing.md#another-kind-of-view
        let replace = rendered != nil
            && (rendered!.type != node.type || !Self.sameKinds(rendered!.views, work.views)
                || lost.contains { !$0.facts.cleared } || rendered!.menuOpening != node.menuOpening
                || rendered!.holdsAddress != node.holdsAddress
                || LibraryContracts.remaking.contains { rendered!.properties[$0] != node.properties[$0] })

        // Nothing to build on: the element is new, or cannot become what is described.
        let previous = replace ? nil : rendered
        work.previous = previous

        // The runs of what this element's walks find, kept while it is the same element.
        let kept = replace ? ElementRuns() : rendered?.runs ?? ElementRuns()
        work.kept = kept
        let watchKeys = node.watches.enumerated().map {
            ElementRuns.Key.watch($0.offset, ObjectIdentifier(type(of: $0.element.value)))
        }
        let stateKeys = node.controlStateListeners.enumerated().map {
            ElementRuns.Key.controlState($0.offset, $0.element.states)
        }
        kept.keep(Set(watchKeys + stateKeys + node.created.indices.map { .created($0) }))

        // A state entered is heard after this render; an element made again arrives in its state, unheard.
        if !replace, let state = work.controlState {
            for (index, listener) in heard {
                found.append(FoundHandler(
                    run: { try await listener.handler.run(state) }, policy: listener.handler.policy,
                    owner: kept.owner(.controlState(index, listener.states))))
            }
        }

        if replace, let rendered = rendered {
            forget(rendered, replacing: true)
        }

        // A transition id's number, and its scope's, are worn while the element says them; one made anew wears them anew, the old
        // one having let go of its own.
        for token in [PropertyKey.transitionID, .transitionScope] {
            let (said, was) = (node.properties[token]?.int, previous?.properties[token]?.int)
            guard said != was else { continue }
            if let was { Renderer.shared.transitionNumbers.unwear(was) }
            if let said { Renderer.shared.transitionNumbers.wear(said) }
        }

        // Armed once the old element is let go: a replaced one starts its engines over under fresh numbers.
        work.engines = arm(node.engines, previous: previous?.engines, at: "the \(node.type) `\(id)`")

        // The laws it declares for bindings, and the engines it declares their animators, stand while it does,
        // weighed once the walk is done.
        // Design: docs/design/core/channels.md#a-law-for-a-binding
        let animators = zip(work.engines, node.engines).compactMap { engine, declared -> MotionDeclarations.Declaration? in
            guard let animator = declared.animates, animator.refused == nil else { return nil }

            return MotionDeclarations.Declaration(key: animator.key, mover: .animator(engine), owner: animator.owner)
        }
        Renderer.shared.motionDeclarations.declare(
            node.motionDeclarations + animators, by: ObjectIdentifier(kept), at: "the \(node.type) `\(id)`")

        // Worn before the ones it wore are let go, so a conversion it keeps never leaves the graph between.
        let graph = Renderer.shared.board.conversions
        converting.forEach(graph.wear)
        previous?.conversions.forEach(graph.unwear)
        work.conversions = converting

        // The channels its engines and readings follow with no property: each a consumer of its state's channel,
        // carried on its channel from here on, one entry a state.
        // Design: docs/design/core/channels.md#a-channels-life
        var consumedByState: [Int32: (state: CarriedImage, entry: HostStateAttachment)] = [:]
        // What the hand moves on the element, as it stands there: a state it moves is consumed too, unless the
        // element wears it already.
        // Design: docs/design/views/interaction.md#what-the-host-is-handed
        let declared = node.program(ViewContract.interaction)
        // A value measured by the view in front stands where the element's layout moves its views by it.
        let layout = node.program(LayoutContract.layout)?.host
        let placedBy = node.driven[.parameters].map { (image: $0.state, lane: $0.lane) }
        let moved = declared.map { declared in
            declared.standing { Interaction.frontComplaint(of: $0, layout: layout, placedBy: placedBy) }
        }
        let local = declared?.standingLocal()
        for complaint in (moved?.complaints ?? []) + (local?.complaints ?? []) { complain(complaint) }
        var hand = moved.map { Interaction(standing: $0.leaves) }
        hand?.press = local?.press
        hand?.drag = local?.drag
        let worn = Set(node.driven.values.map { ObjectIdentifier($0.state) })
        let held = (hand?.consumed ?? []).filter { consumer in
            consumer.image().map { !worn.contains(ObjectIdentifier($0)) } ?? false
        }
        // An engine handed a state the host writes itself would wait for a sample that never comes: said.
        if node.engines.contains(where: { $0.consumes.contains { $0.image() == nil } }) {
            complain("An engine was handed a state that has no channel: the host writes it itself, as a feed. "
                + "No sample of it ever comes.")
        }
        for consumer in consumers + held {
            guard let state = consumer.image() else { continue }

            if state.door == nil { state.door = .animated }
            if state.laneKind == nil { state.laneKind = consumer.laneKind }
            state.inherited = law
            let number = Renderer.shared.number(for: state)
            consumedByState[number] = (state, HostStateAttachment(state: number, direction: .inOut, door: .animated, laneKind: consumer.laneKind))
        }
        let followed = consumedByState.keys.sorted().map { consumedByState[$0]!.entry }
        let followedBefore = Set(previous?.consumed.map(\.state) ?? [])
        for number in consumedByState.keys.sorted() where !followedBefore.contains(number) {
            tie(consumedByState[number]!.state)
        }
        for old in previous?.consumed ?? [] where consumedByState[old.state] == nil {
            untie(old.state, from: id)
        }
        work.consumed = followed

        var patch = HostPatch(id: id, type: node.type)
        patch.replace = replace
        patch.fresh = describeAll || previous == nil
        // Whether its first child is its content is told where it changed, and on a complete element where it does.
        if describeAll || previous == nil ? node.wrapsPageContent : node.wrapsPageContent != previous!.wrapsPageContent {
            patch.wrapsContent = node.wrapsPageContent
        }

        // How this element's values animate: its own plan, or the application's.
        let plan = node.motion
        let standing = law
        let travel = { (values: MotionValues) in
            (plan?.motion(for: values) ?? .inherited).resolved(against: standing)
        }

        // What values with no kind of their own animate at.
        let travels = travel(.all)

        // An element that places children or answered `.motionLaw(_:)` for itself says how
        // its children animate; `.inherited`, the default on both sides, is never said.
        // Design: docs/design/core/identity-and-diffing.md#layout-motion
        // One that said its own last time is heard giving it up, whatever it is.
        let saidItsOwn = previous.map { ($0.law ?? .inherited) != .inherited || $0.lanes != .all } == true
        if NodeType.saysMotion.contains(node.type) || plan?.base != nil || saidItsOwn {
            // Where the place alone snaps, the sizes keep the layout's own law; a view placing none says that one alone.
            let places = NodeType.places.contains(node.type)
            let corner = plan?.motion(for: .place) ?? .inherited
            let mine = node.type == .application ? law : places && corner.kind != .none ? corner : plan?.base ?? .inherited

            // Inherited until told otherwise; the application says its own once.
            let was: MotionLaw? = node.type == .application
                ? (describeAll ? nil : previous?.law)
                : (describeAll ? .inherited : (previous?.law ?? .inherited))

            // Which parts of a child's place animate. Left to the application, a place follows its law as it stands, which the
            // host asks: only what the plan itself holds still is said.
            var lanes = MotionLanes.all
            let isStill = { (values: MotionValues) -> Bool in
                guard places else { return mine.kind == .none }
                return (mine.kind == .inherited ? plan?.motion(for: values) ?? .inherited : travel(values)).kind == .none
            }
            if isStill(.place) { lanes.subtract(.place) }
            if isStill(.width) { lanes.subtract(.width) }
            if isStill(.height) { lanes.subtract(.height) }

            let stood = describeAll ? MotionLanes.all : (previous?.lanes ?? .all)

            if was != mine || stood != lanes {
                patch.layoutMotion = HostLayoutMotion(law: mine, lanes: lanes)
            }
        }

        // Nothing is cleared on an element described from scratch.
        patch.clearedProperties = replace ? [] : lost

        // `.onChanged` against what this continuing element carried last time; a
        // different count starts over.
        // Design: docs/design/core/identity-and-diffing.md#watching-values
        var pairs: [(index: Int, old: Any)] = []
        if let previous = previous, previous.watched.count == node.watches.count {
            pairs = previous.watched.enumerated().map { ($0.offset, $0.element) }
        }
        for (index, old) in pairs {
            let watch = node.watches[index]

            // Nil: the stored value is of another type, and the slot starts over.
            if watch.matches(old) == false {
                let new = watch.value
                found.append(FoundHandler(
                    run: { try await watch.run(old, new) }, policy: watch.policy,
                    owner: kept.owner(.watch(index, ObjectIdentifier(type(of: watch.value)))), debounce: watch.debounce))
            }
        }

        // The events of the application's it hears, subscribed while it stands.
        kept.listen(to: node.hostEvents)

        // `.onCreated` for an element that was not here.
        // Design: docs/design/core/identity-and-diffing.md#created-and-destroying
        if previous == nil {
            for (index, created) in node.created.enumerated() {
                found.append(FoundHandler(run: created, owner: kept.owner(.created(index))))
            }

            // A node type the host does not realize is said once, with near misses.
            if let unrealized = HostRealizations.unrealized(node.type) {
                complain(unrealized)
            }
        }

        // Every property when there is nothing to compare against, or on a resync.
        let changed = previous.map { was in
            node.properties.filter { key, value in was.properties[key] != value }
        } ?? node.properties

        patch.properties = describeAll ? node.properties : changed

        #if DEBUG
        // A member the host's register says it does not realize on this element is said once - not one the library
        // wrote itself, its author having said nothing, nor a mark only the library writes.
        // Design: docs/design/core/contracts.md#unrealized-names
        for key in patch.properties.keys.sorted()
        where patch.properties[key] != key.facts.unsaid && !key.facts.writtenByStateUI {
            if let unhonored = HostRealizations.unhonored(key.key, on: node.type) { complain(unhonored) }
        }
        #endif

        // A property that changed on a continuing element animates to its new value.
        // Design: docs/design/core/identity-and-diffing.md#transitions
        if !describeAll, !replace, previous != nil, plan != nil || travels.kind != .none {
            // A value taken away travels by the value it was, back to where its host rests it.
            let taken = patch.clearedProperties.compactMap { property in rendered?.properties[property].map { (property, $0) } }
            for (property, value) in patch.properties.map({ ($0.key, $0.value) }) + taken
            where value.moves && property.facts.travels
                && patch.describedMotions[property] == nil {
                if property == .rows || property == .columns, value.values?.first == .nothing { continue }
                let groups = property.facts.moves
                let moves = travel(groups.isEmpty ? value.kind : groups)

                if moves.kind == .none { continue }

                patch.describedMotions[property] = HostDescribedMotion(law: moves)
            }
        }

        // Handler ids are kept per event, assigned in name order.
        // Design: docs/design/core/identity-and-diffing.md#handlers-and-their-ids
        var events: [EventKey: Int] = [:]
        for (name, written) in node.events.sorted(by: { $0.key < $1.key }) {
            let handlerId = previous?.events[name] ?? allocateHandlerId()
            events[name] = handlerId
            let registration = register(written, under: handlerId)
            guard let key = reads.first(where: { $0.event == name })?.property, let value = node.properties[key] else {
                registration.shown = nil
                continue
            }
            // Keep the usual patch when the model changes. Also correct a native value the model took back.
            // Design: docs/design/views/bindings.md#two-way-controls
            if let shown = registration.shown, shown != value { patch.properties[key] = value }
            registration.shown = value
            work.ownReads.insert(ObjectIdentifier(registration))
            work.reads.insert(ObjectIdentifier(registration))
        }

        // A page listening for its disappearing hears its appearing too, so the core knows it stands shown.
        // Design: docs/design/host/pages.md#a-page-that-leaves-the-tree
        if node.type == .page, events[.disappearing] != nil, events[.appearing] == nil {
            let handlerId = previous?.events[.appearing] ?? allocateHandlerId()
            events[.appearing] = handlerId
            register([], under: handlerId)
        }
        if node.type == .page { keepPhases(events) }

        if let previous = previous {
            // An event this element no longer handles takes its id and its runs with it.
            for (name, handlerId) in previous.events.sorted(by: { $0.key < $1.key }) where events[name] == nil {
                handlers.removeValue(forKey: handlerId)?.orphan()
                forgetPhase(handlerId)
            }
        }

        // Sent when the handled set changed; an empty map only for a continuing element.
        let eventsChanged = describeAll || previous == nil
            ? !events.isEmpty
            : Set(events.keys) != Set(previous!.events.keys)

        if eventsChanged {
            patch.events = .replace(events.mapValues { Int32($0) })
        }
        work.events = events

        // The properties driven to a state, numbered in walk and name order; the set is
        // sent whenever it changed, an emptied one included.
        // Design: docs/design/core/identity-and-diffing.md#driven-properties
        var driven: [PropertyKey: HostStateAttachment] = [:]

        for key in node.driven.keys.sorted() {
            let registration = node.driven[key]!
            let state = registration.state

            // `.inherited` on a state is the application's motion, whoever shows it: a channel is every receiver's,
            // and no receiver's own `.motionLaw(_:)` decides it.
            // Design: docs/design/core/channels.md#which-motion
            state.inherited = standing
            state.door = registration.door
            state.laneKind = registration.laneKind

            driven[key] = HostStateAttachment(
                state: Renderer.shared.number(for: state),
                direction: registration.direction,
                door: registration.door,
                laneKind: registration.laneKind,
                lane: registration.lane)

            if previous?.driven[key]?.state != driven[key]!.state { tie(state) }
        }

        // A tie this element no longer has is a channel fewer for its state, and an answer fewer.
        for (key, old) in previous?.driven ?? [:] where driven[key]?.state != old.state {
            untie(old.state, from: id)
        }

        let tiesChanged = describeAll || previous == nil
            ? !driven.isEmpty
            : driven != previous!.driven

        // Which ties a state the control is in covers goes with them, or alone where the ties stand.
        // Design: docs/design/views/styles.md#a-state-over-a-binding
        if tiesChanged {
            patch.driven = .replace(driven, covered: work.covered)
        } else if describeAll || previous == nil ? !work.covered.isEmpty : work.covered != previous!.covered {
            patch.driven = .cover(work.covered)
        }
        if describeAll || previous == nil ? !followed.isEmpty : followed != previous!.consumed {
            patch.consumed = .replace(followed)
        }
        if let canvas {
            if describeAll || previous?.canvas != work.canvas { patch.canvas = .replace(canvas.host()) }
            if previous?.canvas?.valueType != canvas.valueType {
                patch.properties[.input] = node.properties[.input]
                patch.describedMotions[.input] = nil
            }
        } else if previous?.canvas != nil, !describeAll {
            patch.canvas = .clear
        }
        // A program is told again where its description made another; one no longer written is cleared.
        if let program = node.program(LayoutContract.layout)?.host {
            let told = previous?.layout
            if describeAll || told?.slot != program.slot || told?.revision != program.revision {
                patch.layout = .replace(program)
            }
            work.layout = (program.slot, program.revision)
        } else if previous?.layout != nil, !describeAll {
            patch.layout = .clear
        }
        // What the hand moves is told again where it changed; said no longer, it is cleared.
        // A press's effect is the application's code: the object the host keeps stands while the view does, and
        // every description hands it its own.
        let effect = hand?.press.map { press -> HostPressEffect in
            let kept = previous?.pressEffect ?? HostPressEffect(press.effect)
            kept.offset = press.effect
            return kept
        }
        let handed = hand?.program(pressedBy: effect) { Renderer.shared.number(for: $0) }
        if let handed, !handed.isEmpty {
            if describeAll || previous?.interaction != handed { patch.interaction = .replace(handed) }
            work.interaction = handed
            work.pressEffect = effect
        } else if previous?.interaction != nil, !describeAll {
            patch.interaction = .clear
        }
        work.driven = driven
        work.patch = patch
    }
}
