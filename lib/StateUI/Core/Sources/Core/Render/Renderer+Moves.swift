// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The movements sent to a view's properties through its aim: accepted against the element standing there, and
// carried by the next message as a patch of that element.
// Design: docs/design/core/acts.md#a-movement-sent-to-a-property

extension Renderer {
    /// Accepts a movement of the property `key` names to `value`, on the view the aim behind `box` stands on.
    /// A property the element does not wear, or the host does not realize there, is refused before anything
    /// is written. One a state drives is moved through the state: every view showing it goes with it. One whose
    /// description does not travel has no road of its own, and with no state behind it nothing receives it.
    func move<Value>(
        aimedThrough box: AimBox, _ key: MovingKey<Value>, to value: Value, under motion: Motion
    ) throws -> MotionRun {
        let (node, place) = try aimed(box, for: "move")
        guard key.isWorn(box.declaration), HostRealizations.unhonored(key.property.key, on: node.type) == nil else {
            return MotionRun(ended: .notStarted(.unsupportedProperty))
        }
        if let mover = node.movers[key.property] { return mover.move(value, key.crossing(value), motion) }
        guard key.property.facts.travels else { return MotionRun(ended: .notStarted(.noReceiver)) }

        // A color of the theme is the one in force as the movement is accepted.
        let described = key.crossing(value)
        let target = described.isThemed ? described.resolvingTheme() : described
        let rule = node.plan?.motion(for: target.kind.union(key.moves)) ?? .inherited
        let law = motion.resolved(against: rule.resolved(against: differ.motion))

        let targets = node.targets ?? LocalTargets()
        node.targets = targets
        let run = targets.move(key.property, to: target, under: law)
        carry(targets, at: place)
        return run
    }

    /// Stops the movement of the property `key` names where the host shows it - the state's, where a state
    /// drives the property, which takes the value it stops at or refuses the stop; nothing where none is under
    /// way.
    func stop<Value>(aimedThrough box: AimBox, _ key: MovingKey<Value>) throws {
        let (node, place) = try aimed(box, for: "stop")
        if let mover = node.movers[key.property] { return try mover.stop() }
        guard let targets = node.targets else { return }

        targets.stop(key.property)
        if targets.hasWork { carry(targets, at: place) }
    }

    /// The element the aim behind `box` stands on, and where - or why nothing may be sent to it.
    private func aimed(_ box: AimBox, for act: String) throws -> (node: RenderedNode, place: [ElementID]) {
        // A superseded run's movement never leaves: it fails as the run's cancellation.
        guard HandlerRun.admits("a movement") else { throw CancellationError() }
        guard HostTeardown.current == nil else {
            throw StateUIError.notPerformed(act: act, reason: "the application's host is closing")
        }
        guard !ConversionEvaluation.running else {
            throw StateUIError.notPerformed(act: act, reason: "a conversion's arithmetic sends no movement")
        }

        _ = try box.target
        guard let place = box.place, let node = rendered?.chain(to: place)?.last else {
            throw StateUIError.notPerformed(act: act, reason: "its view is no longer on screen")
        }
        return (node, place)
    }

    /// The next message carries what `targets` holds for it, and is asked for.
    private func carry(_ targets: LocalTargets, at place: [ElementID]) {
        if !moving.contains(where: { $0.targets === targets }) { moving.append((targets, place)) }
        setNeedsTurn()
    }

    /// What the movements accepted since the last message ask of the host: a patch from the root down to each
    /// element moved, nil where none is, and the movements to stop. An element that left, or one another stands
    /// in the place of, is carried no more.
    func takeMoves() -> (patch: HostPatch?, stops: [HostPropertyStop]) {
        defer { moving.removeAll() }

        var patch: HostPatch?
        var stops: [HostPropertyStop] = []
        for (targets, place) in moving where !targets.isDetached {
            // An element keeps its place while it stands: another there means this one left.
            guard let chain = rendered?.chain(to: place), let node = chain.last, node.targets === targets else {
                targets.detach()
                continue
            }

            let (moved, stopped) = targets.take()
            stops += stopped.map { HostPropertyStop(place: chain.map(\.id), property: $0) }
            guard !moved.isEmpty else { continue }

            var own = HostPatch(id: node.id, type: node.type)
            for carried in moved {
                own.properties[carried.property] = carried.value
                own.transitions[carried.property] = carried.transition
            }

            let whole = chain.dropLast().reversed().reduce(own) { inner, holder in
                var outer = HostPatch(id: holder.id, type: holder.type)
                outer.children = .changed([inner])
                return outer
            }
            patch = patch.map { $0.merging(whole) } ?? whole
        }
        return (patch, stops)
    }
}

extension RenderedNode {
    /// The elements from this one down to the one standing at `place` - this element's key first - or nil
    /// where none stands there.
    func chain(to place: [ElementID]) -> [RenderedNode]? {
        guard place.first == id else { return nil }

        var chain = [self]
        for key in place.dropFirst() {
            guard let next = chain[chain.count - 1].children.first(where: { $0.id == key }) else { return nil }
            chain.append(next)
        }
        return chain
    }
}
