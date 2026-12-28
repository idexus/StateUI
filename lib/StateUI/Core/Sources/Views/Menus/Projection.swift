// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a context - a menu, a bar - makes of a view written there: the node it stands as, and what written on the
/// view was left out or keeps it from standing there, each by name.
/// Design: docs/design/views/builders.md#a-view-written-in-another-context
struct Projection {
    /// The node the view stands as.
    var made: Node

    /// The names of what was written on the view and left out.
    var leftOut: [String] = []

    /// The names of what was written on the view that keeps it from standing there.
    var refusing: [String] = []

    /// Whether it was given not to be shown, as a value.
    var hidden = false

    /// Whether it says no words the context can show - none, or from a state it cannot read - where its words are
    /// what it is there.
    var wordless = false

    /// Whether the view stands nowhere there.
    var refused: Bool { hidden || wordless || !refusing.isEmpty }
}

extension Node {
    /// What a context makes of this view on `fresh`, by `rules`: who the view is and what the made node takes are
    /// its; the rest is left out, and a behavior the context cannot honor keeps it off - each by name.
    @MainActor
    func projected(onto fresh: Node, by rules: ProjectionRules) -> Projection {
        let node = self
        var made = Projection(made: fresh)
        made.made.identity = node.identity
        if rules.carriesControl { made.made.control = node.control }

        let shown = VisualElementContract.isVisible.token
        let own = rules.own.union(ProjectionRules.pageLook)
        for (key, value) in node.properties where !own.contains(key) {
            if key == shown {
                // A state written later than the value took it over.
                made.hidden = node.driven[shown] == nil && value == .bool(false)
            } else if rules.refusing.contains(key) {
                made.refusing.append(Self.memberName(key.name))
            } else if key != StyledElementContract.style.token || rules.carriesStyle, rules.carried.contains(key.key) {
                made.made.properties[key] = value
            } else {
                made.leftOut.append(Self.memberName(key.name))
            }
        }
        // A member from a state - carried, or read as the view is described - is read as the made node is
        // described where the context takes it, else refuses what refuses, else is left out.
        for key in node.driven.keys where !own.contains(key) {
            if key == shown, node.driven[key]?.current != nil {
                // Being shown from a state goes with the made node, which its holder reads as it is described.
                made.made.driven[key] = node.driven[key]
            } else if rules.readStates.contains(key) {
                if made.carry(key, of: node) == .unread { made.leftOut.append(Self.memberName(key.name)) }
            } else if Self.refusesFromAState(key, rules) {
                made.refusing.append(Self.memberName(key.name))
            } else {
                made.leftOut.append(Self.memberName(key.name))
            }
        }
        for read in node.describedReads {
            guard let key = read.property, !own.contains(key) else { continue }
            if rules.readStates.contains(key) {
                made.made.describedReads.append(read)
            } else if Self.refusesFromAState(key, rules) {
                made.refusing.append(Self.memberName(key.name))
            } else {
                made.leftOut.append(Self.memberName(key.name))
            }
        }
        for state in node.controlStates {
            guard state.owner == nil, rules.carriedControlStates.contains(state.key) else {
                made.leftOut.append("controlState")
                continue
            }
            var kept = state
            kept.setters = state.setters.filter { key, _ in
                let worn = key != StyledElementContract.style.token && rules.carried.contains(key.key)
                if !worn { made.leftOut.append(Self.memberName(key.name)) }
                return worn
            }
            made.made.controlStates.append(kept)
        }
        // The numbers of the values offered go where the made node has them; they are nobody's writing to leave out.
        if let offered = node.valueNumbers, rules.carried.contains(offered.key.key) { made.made.valueNumbers = offered }
        for (key, handlers) in node.events {
            if rules.carriedEvents.contains(key) {
                made.made.events[key, default: []] += handlers
            } else {
                made.refusing.append(Self.memberName(key.name))
            }
        }
        for key in node.programs.keys {
            if key == ViewContract.interaction.key { made.refusing.append("interaction") } else { made.leftOut.append("\(key)") }
        }
        // What stands in the view's slots: a context menu has no press to open it here and is left out; a sheet, a
        // popover or a bar of its own would never show, and refuses it.
        for child in node.children where !rules.passedChildren.contains(child.type) {
            if child.type == ContextMenuContract.nodeType {
                made.leftOut.append("contextMenu")
            } else if child.type == ControlContentContract.nodeType {
                // A menu and a bar show the control's words and picture: its content is never made here.
                made.leftOut.append("content")
            } else {
                made.refusing.append(child.type.name)
            }
        }
        // The made node is a node of the tree: what the core runs for any node - a watch, its creation, its
        // leaving - runs for it. The states a context's node is in are heard where it carries them.
        made.made.watches = node.watches
        made.made.created = node.created
        made.made.destroying = node.destroying
        for listener in node.controlStateListeners {
            if !rules.carriedControlStates.isEmpty,
               listener.states.map({ $0.isSubset(of: rules.carriedControlStates) }) ?? true {
                made.made.controlStateListeners.append(listener)
            } else {
                made.refusing.append("onControlStateChanged")
            }
        }
        for (field, written) in [
            ("localDrop", node.localDrop != nil), ("control", !rules.carriesControl && node.control != nil), ("onHostEvent", !node.hostEvents.isEmpty),
            ("engine", !node.engines.isEmpty), ("samples", !node.shownReadings.isEmpty),
            ("frameKey", node.frameRequest?.key != nil), ("onFramesChanged", node.frameRequest?.collects != nil),
        ] where written { made.refusing.append(field) }
        for (field, written) in [
            ("motionLaw", node.motion != nil || !node.motionDeclarations.isEmpty),
            ("environment", !node.environments.isEmpty),
            ("composed", node.composed != nil), ("page", node.pageValues != nil || node.wrapsPageContent),
            ("producer", node.producer != nil),
            ("identityScope", node.identityKeys != nil || node.parksScopedViews),
            ("split", node.split != nil), ("items", node.itemIdentities != nil),
        ] where written { made.leftOut.append(field) }
        return made
    }

    /// Whether `key` from a state keeps the view off: its being shown where no holder can read it, its being
    /// presented, or a behavior the context cannot honor.
    private static func refusesFromAState(_ key: PropertyKey, _ rules: ProjectionRules) -> Bool {
        key == VisualElementContract.isVisible.token || key == PresentedElementContract.isPresented.token
            || rules.refusing.contains(key)
    }

    /// A member's own name, its contract's left off.
    static func memberName(_ name: String) -> String {
        name.split(separator: ".").last.map(String.init) ?? name
    }
}

extension Projection {
    /// How a member of a view went onto the made node.
    enum Carried {
        /// Written, or read from a state as the made node is described.
        case carried
        /// From a state the context cannot read as it describes the made node: none went.
        case unread
        /// The view says none.
        case none
    }

    /// `key` of `node` onto the made node: written, or its state's read as the made node is described - the made
    /// node is handed a value, never a state it would have to follow itself.
    /// Design: docs/design/views/builders.md#a-view-written-in-another-context
    @MainActor
    mutating func carry(_ key: PropertyKey, of node: Node) -> Carried {
        if let attachment = node.driven[key] {
            guard let current = attachment.current else { return .unread }
            let kind = attachment.laneKind
            made.readsWhenDescribed(writing: key) { made in
                if let value = current().memberValue(as: kind) { made.properties[key] = value }
            }
            return .carried
        }
        guard let written = node.properties[key] else { return .none }
        made.properties[key] = written
        return .carried
    }
}
