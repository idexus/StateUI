// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A control holding content, as the views in it meet it on the walk: its kind, what the user does to it, and what
/// it and everything holding it say of its enablement.
/// Design: docs/design/views/controls.md#a-part-in-its-controls-state
struct ControlOwner {
    let type: NodeType
    let activity: ControlActivity

    /// Whether a drag may take it: it is dragged only then.
    let drags: Bool

    /// A toggle's value its parts follow; nil for a control holding none.
    let setting: Setting?
    var enablements: [Enablement] = []

    /// A toggle's value as the host shows it - a bound state's first, else the one stated - read as its parts are
    /// described.
    struct Setting {
        private let stated: Bool?
        private let bound: StateAttachment?

        /// What `node` says; nil where it says nothing of its value.
        @MainActor
        init?(_ node: Node) {
            stated = node.properties[.isOn]?.bool
            bound = node.driven[.isOn].flatMap { $0.direction == .in ? nil : $0 }
            if stated == nil, bound == nil { return nil }
        }

        /// Whether it is on - reading a bound state, which makes the part its reader.
        func isOn() -> Bool? {
            bound?.current.flatMap { Bool(carried: $0()) } ?? stated
        }

        /// What a view carried whole in the content compares of it, for a toggle of `type`.
        func key(of type: NodeType) -> BranchKey? {
            if let bound { return .ownerTurnedBy(type, ObjectIdentifier(bound.state)) }
            return stated.map { .ownerStated(type, on: $0) }
        }
    }

    /// What a view carried whole in the content compares of the owner.
    var key: BranchKey? { setting?.key(of: type) }
}

/// What a control's content may hold, one place.
/// Design: docs/design/views/controls.md#a-controls-own-content
enum ControlContentRules {
    /// The views that take no hand and no keyboard: words, pictures, shapes, room, what shows progress and the
    /// layouts holding them.
    static let passive: Set<NodeType> = [
        .text, .textSpans, .textSpan, .image, .stack, .zStack, .grid, .spacer, .separator, .surface, .canvas,
        .rectangle, .ellipse, .capsule, .line, .path, .polygon, .polyline, .progressBar, .spinner, .anchor,
    ]

    /// What the hand does to a view that hears it.
    static let hand: Set<EventKey> = [
        .clicked, .tapped, .longPressed, .panUpdated, .pinchUpdated, .rotationUpdated, .swiped, .keyPressed,
        .dragStarting, .textDropped, .filesDropped, .pointerPressed, .pointerReleased,
    ]

    /// Whether `node` takes the hand or the keyboard itself: a control, a view hearing a gesture, words the user
    /// selects, a view with a menu of its own.
    @MainActor
    static func takesInput(_ node: Node) -> Bool {
        if !passive.contains(node.type) || !node.programs.isEmpty { return true }
        if node.events.keys.contains(where: hand.contains) { return true }
        if node.properties[TextContract.isSelectable.token]?.bool == true { return true }
        return node.children.contains { $0.type == .contextMenu }
    }

    /// Whether `node` has no words and no label to be named by: neither written nor carried by a state.
    @MainActor
    static func isUnnamed(_ node: Node) -> Bool {
        func says(_ key: PropertyKey) -> Bool {
            node.driven[key] != nil || node.properties[key]?.string.map { !$0.isEmpty } == true
        }
        return !says(TextElementContract.text.token) && !says(.accessibilityLabel)
    }

    /// What the author is told once of a view left out of a control's content.
    static func leftOut(_ node: Node, of owner: NodeType) -> String {
        "A \(owner.name)'s content holds a \(node.type.name) that takes input itself, which a control's content "
            + "cannot: the \(node.type.name) is left out. Content holds words, pictures, shapes and the layouts "
            + "holding them."
    }

    /// What the author is told once of a control showing content with neither words nor a label to name it: a reader
    /// meets the control alone, and the content says nothing to it.
    static func unnamed(_ owner: NodeType) -> String {
        "A \(owner.name) showing content has no words to name it to assistive technology, which meets it alone and "
            + "not its content: give it words or `.accessibilityLabel`."
    }

    /// The states of a toggle and of a link no host reports: their press.
    static let unheardOfAToggleOrALink: Set<InternedName> = [ControlStateName.pressed]

    /// What the author is told once of a part following a state of its toggle that no host reports.
    static func unheard(_ state: InternedName, of owner: NodeType) -> String {
        "A view follows the \(state.name.lowercased()) state of the \(owner.name) holding it, which no host reports of a "
            + "\(owner.name): the rule never holds. A part follows its enablement and the pointer over it, and a toggle's value."
    }

    /// What the author is told once of a part's rule naming a control no one holds it in.
    static func noOwner(_ owner: NodeType) -> String {
        "A view says how it looks in a state of the \(owner.name) holding it, and no \(owner.name) holds it in "
            + "its content: the rule is left out."
    }
}

extension Differ {
    /// A control holding content says so, and its slot stands its views as the control's: deaf to the hand, which
    /// reaches the control, and out of a screen reader's way, which meets the control alone.
    /// Design: docs/design/views/controls.md#a-controls-own-content
    func prepareContent(_ work: ElementWork, _ node: inout Node, rendered: RenderedNode?) {
        if let activity = work.activity, node.children.contains(where: { $0.type == .controlContent }) {
            node.properties[.showsContent] = .bool(true)
            pendingContent = ControlOwner(
                type: node.type, activity: activity, drags: node.program(ViewContract.interaction)?.drag != nil,
                setting: ControlOwner.Setting(node))
            work.pendsContent = true
            if ControlContentRules.isUnnamed(node) { complain(ControlContentRules.unnamed(node.type)) }
        }

        guard node.type == .controlContent else { return }
        if var owner = pendingContent ?? rendered?.contentOwner {
            owner.enablements = enablements
            work.contentOwner = owner
        }
        pendingContent = nil
        for index in node.children.indices {
            node.children[index].properties[.ignoresInput] = .bool(true)
            node.children[index].properties[.accessibilityPresence] = AccessibilityPresence.hiddenWithContents.memberValue
        }
    }

    /// Lays over a part's values the setters of the states that hold of each kind of control it names - the
    /// nearest one holding it in its content - the part reading what they follow; answers the driven properties
    /// they cover.
    /// Design: docs/design/views/controls.md#a-part-in-its-controls-state
    func resolveOwnerStates(_ node: inout Node, reads: inout Set<ObjectIdentifier>) -> [PropertyKey] {
        var laid: [PropertyKey: MemberValue] = [:]
        let kinds = Set(node.controlStates.compactMap(\.owner)).sorted { $0.name < $1.name }

        for kind in kinds {
            guard let owner = owners.last(where: { $0.type == kind }) else {
                complain(ControlContentRules.noOwner(kind))
                continue
            }
            let declared = Set(node.controlStates.filter { $0.owner == kind }.map(\.key))
            if kind == ToggleContract.nodeType || kind == LinkContract.nodeType {
                for state in declared.intersection(ControlContentRules.unheardOfAToggleOrALink).sorted() {
                    complain(ControlContentRules.unheard(state, of: kind))
                }
            }
            let facts = ReadScope.collect(into: &reads) { () -> ControlStateRules.Facts in
                let doing = owner.activity.read()
                return ControlStateRules.Facts(
                    disabled: declared.contains(ControlStateName.disabled) && owner.enablements.contains { !$0.isEnabled() },
                    dragging: doing.held && owner.drags, pressed: doing.pressed, hovered: doing.hovered,
                    focused: doing.focused,
                    isOn: declared.contains(ControlStateName.on) || declared.contains(ControlStateName.off)
                        ? owner.setting?.isOn() : nil)
            }
            laid.merge(ControlStateRules.laid(node.controlStates, of: kind, facts: facts)) { _, setter in setter }
        }

        node.properties.merge(laid) { _, setter in setter }
        return node.driven.filter { laid[$0.key] != nil && $0.value.door == .animated }.keys.sorted()
    }
}
