// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension StyleTarget {
    /// What changes while this control is in a state - the same thing a style
    /// says, said about one control.
    ///
    ///     Button("Save") { save() }
    ///         .controlState(.disabled) { $0.textColor(Palette.disabled) }
    ///
    /// A state written here is written over the state of the same name in the
    /// control's style, one setter at a time. Leaving the state gives the
    /// control its own values back, and where several states hold, the first of
    /// disabled, dragging, pressed, hovered, focused, on and off wins a value.
    ///
    /// - Parameters:
    ///   - state: which state these setters describe. What is offered after
    ///     the dot is the states this control actually enters.
    ///   - setters: the property values in force while the control is there.
    public func controlState(
        _ state: ControlState<Self>,
        _ setters: (Styling<Self, StyleScope.InControlState>) -> Styling<Self, StyleScope.InControlState>
    ) -> Modified {
        let values = setters(Styling<Self, StyleScope.InControlState>(key: nil)).node.properties
        return declare(DeclaredState(key: state.key, setters: values))
    }

    /// What changes on this view while the control holding it in its content is in a state - a part's look in its
    /// owner's state, with no content made again.
    ///
    ///     Button("My account", action: openAccount)
    ///         .content {
    ///             Image(.platform(.forward))
    ///                 .controlState(.pressed, of: Button.self) { $0.opacity(0.5) }
    ///         }
    ///
    /// The owner is the nearest control of that kind holding the view in its content; with none, the rule is left
    /// out and said once. A state of the view's own wins a value over its owner's. On a page a menu is the button
    /// opening it, so `of: Menu.self` and `of: Button.self` name one owner there.
    ///
    /// - Parameters:
    ///   - state: which of the owner's states these setters describe.
    ///   - owner: the kind of control holding the view - `Button.self`, `Menu.self`; a kind that holds no content
    ///     does not compile.
    ///   - setters: the property values in force while the owner is there.
    public func controlState<Owner: ControlContentElement>(
        _ state: ControlState<Owner>,
        of owner: Owner.Type,
        _ setters: (Styling<Self, StyleScope.InControlState>) -> Styling<Self, StyleScope.InControlState>
    ) -> Modified {
        let values = setters(Styling<Self, StyleScope.InControlState>(key: nil)).node.properties
        return declare(DeclaredState(key: state.key, owner: Owner.contentOwner, setters: values))
    }

    /// A state of this control's that changes nothing - declared so the
    /// control can be heard entering it.
    ///
    ///     Button("Save") { save() }
    ///         .controlState(.normal)
    ///         .controlState(.pressed) { $0.opacity(0.6) }
    ///
    /// - Parameter state: the state, changing nothing.
    public func controlState(_ state: ControlState<Self>) -> Modified {
        declare(DeclaredState(key: state.key))
    }

    /// Runs when this control enters one of the named states - where a state
    /// can animate rather than only be set.
    ///
    ///     @State private var lift = 1.0
    ///
    ///     ZStack { Text("Open") }
    ///         .scale($lift)
    ///         .onControlStateChanged([.hovered, .normal]) { state in
    ///             try $lift.motionChannel?.move(to: state == .hovered ? 1.03 : 1, .eased(.milliseconds(120)))
    ///         }
    ///
    /// It runs after the render in which the control entered the state, never
    /// for the state it arrives in. The states named are declared without
    /// changing how the control looks; naming none hears every state the
    /// control declares, and `.normal`.
    ///
    /// - Parameters:
    ///   - states: the states to hear; none hears every state.
    ///   - handler: what to run, given the state entered.
    public func onControlStateChanged(
        _ states: [ControlState<Self>] = [],
        _ handler: @escaping @MainActor (ControlState<Self>) throws -> Void
    ) -> Modified {
        listening(states, GatedValueHandler(step: { try handler(ControlState<Self>($0)) }))
    }

    /// The same, with a handler that awaits: its `policy` says what entering a
    /// state does while a run is under way.
    ///
    /// - Parameters:
    ///   - states: the states to hear; none hears every state.
    ///   - policy: what the handler passes through: what entering a state does while a run is under way.
    ///   - handler: what to run, given the state entered.
    public func onControlStateChanged(
        _ states: [ControlState<Self>] = [],
        policy: GatePolicy,
        _ handler: @escaping ValueEventHandler<ControlState<Self>>
    ) -> Modified {
        listening(states, GatedValueHandler(run: { try await handler(ControlState<Self>($0)) }, gate: .own(policy)))
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onControlStateChanged(
        _ states: [ControlState<Self>] = [],
        gate: Gate,
        _ handler: @escaping ValueEventHandler<ControlState<Self>>
    ) -> Modified {
        listening(states, GatedValueHandler(run: { try await handler(ControlState<Self>($0)) }, gate: .shared(gate)))
    }

    /// Hears the control entering `states`, which the listener's naming declares.
    private func listening(_ states: [ControlState<Self>], _ handler: GatedValueHandler<InternedName>) -> Modified {
        modified { node in
            node.controlStateListeners.append(ControlStateListener(
                states: states.isEmpty ? nil : Set(states.map { $0.key }), handler: handler))
        }
    }

    /// Writes one state into the control's own list.
    /// Design: docs/design/views/styles.md#arranging-states
    private func declare(_ state: DeclaredState) -> Modified {
        modified { $0.controlStates = written($0.controlStates, adding: state) }
    }
}
