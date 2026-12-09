// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which state a control is in, and what it shows there: StateUI's own rules, one place.
/// Design: docs/design/views/styles.md#which-state-a-control-is-in
enum ControlStateRules {
    /// What the states follow: the control's values and what the user is doing to it.
    struct Facts: Equatable {
        var disabled = false
        var dragging = false
        var pressed = false
        var hovered = false
        var focused = false

        /// Whether it is on; nil for a control that is neither.
        var isOn: Bool?
    }

    /// The states in the order they come first: the first that holds is the control's state, and wins a value.
    static let precedence = [
        ControlStateName.disabled, ControlStateName.dragging, ControlStateName.pressed, ControlStateName.hovered,
        ControlStateName.focused,
        ControlStateName.on, ControlStateName.off,
    ]

    /// The state a control is in when no other of its states holds, written or not.
    static let normal = ControlStateName.normal

    /// Whether `state` holds for these facts; Normal is not asked.
    static func holds(_ state: InternedName, _ facts: Facts) -> Bool {
        switch state {
        case ControlStateName.disabled: facts.disabled
        case ControlStateName.dragging: facts.dragging
        case ControlStateName.pressed: facts.pressed
        case ControlStateName.hovered: facts.hovered
        case ControlStateName.focused: facts.focused
        case ControlStateName.on: facts.isOn == true
        case ControlStateName.off: facts.isOn == false
        default: false
        }
    }

    /// The states among `declared` that hold, in precedence order.
    static func holding(_ declared: Set<InternedName>, facts: Facts) -> [InternedName] {
        precedence.filter { state in holds(state, facts) && declared.contains(state) }
    }

    /// The setters of every state with values that holds, the first in precedence winning a value; Normal's where
    /// none holds - a state that sets nothing, or only a listener names, is heard, never shown. What is laid over a
    /// control's values, and what covers the ties under them.
    static func laid(_ states: [DeclaredState], holding: [InternedName]) -> [PropertyKey: MemberValue] {
        var result: [PropertyKey: MemberValue] = [:]
        let states = states.filter { $0.owner == nil }
        let shown = holding.filter { key in states.contains { $0.key == key && !$0.setters.isEmpty } }

        for key in (shown.isEmpty ? [normal] : shown).reversed() {
            guard let state = states.first(where: { $0.key == key }) else { continue }
            result.merge(state.setters) { _, setter in setter }
        }

        return result
    }

    /// What a part follows of the control holding it wherever that control holds content: its press, the pointer
    /// over it and the keyboard in it - and the hand taking it, where a drag may (`drags`).
    /// Design: docs/design/views/controls.md#a-part-in-its-controls-state
    static func followedByParts(drags: Bool) -> Set<InternedName> {
        let always: Set<InternedName> = [ControlStateName.pressed, ControlStateName.hovered, ControlStateName.focused]
        return drags ? always.union([ControlStateName.dragging]) : always
    }

    /// The setters of a part's states of the `owner` holding it that hold for the owner's `facts`: what
    /// `laid(_:holding:)` gives for the states it declares of that kind of control.
    static func laid(_ states: [DeclaredState], of owner: NodeType, facts: Facts) -> [PropertyKey: MemberValue] {
        let ofOwner = states.filter { $0.owner == owner }.map { DeclaredState(key: $0.key, setters: $0.setters) }
        return laid(ofOwner, holding: holding(Set(ofOwner.map(\.key)), facts: facts))
    }

    /// `properties` with `laid(_:holding:)` over them.
    static func resolved(_ properties: [PropertyKey: MemberValue], states: [DeclaredState], holding: [InternedName]) -> [PropertyKey: MemberValue] {
        properties.merging(laid(states, holding: holding)) { _, setter in setter }
    }
}
