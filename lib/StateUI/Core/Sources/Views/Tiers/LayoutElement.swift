// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The properties every layout has, shared by the control and its `Style`.
public protocol LayoutProperties: ViewProperties {}

/// An element that arranges children: a stack, `Grid`, `SplitView`, `ZStack` or a custom `Layout`.
/// Use this constraint for shared layout modifiers. To supply your own placement rule, build a `Layout`; you
/// create one, you do not conform a type to it. A padding is `PaddingElement`'s, which the stacks, `Grid` and
/// `SplitView` take and a `Layout` does not.
public protocol LayoutElement: View, LayoutProperties, BorderElement, KeyboardElement where Modified == Self {}

extension LayoutProperties {
    /// Whether a child drawn outside the layout's bounds is cut off at them.
    public func clipsContent(_ value: Bool) -> Modified {
        setValue(LayoutElementContract.clipsContent, value)
    }

    /// Whether the layout's own empty area lets input through to whatever is
    /// behind it, while its children still answer - an overlay whose buttons
    /// float over a page that stays in reach.
    ///
    ///     Grid { panel }.letsInputThrough(true)
    ///
    /// `.ignoresInput(true)` is the other half: the view and everything in it
    /// let input through. Where both are set, `ignoresInput` wins.
    public func letsInputThrough(_ value: Bool) -> Modified {
        setValue(LayoutElementContract.letsInputThrough, value)
    }

    /// The edges on which this layout runs under what stands over its page -
    /// the bars, a notch, the home indicator, the on-screen keyboard; on the
    /// others it stands clear of them.
    ///
    ///     VStack { … }.ignoresSafeArea(.all)             // edge to edge
    ///     Grid { … }.ignoresSafeArea([.start, .top])
    ///
    /// A page's own layout is the one that runs under them; a layout deeper in
    /// stands where its page puts it, and a page with nothing over it changes
    /// nothing. A scroller filling a page that runs under the bars keeps its
    /// first and last content clear of them. A header meant to reach the top
    /// edge wants `.top`: its content then sits where its padding says.
    public func ignoresSafeArea(_ edges: SafeAreaEdges) -> Modified {
        setValue(LayoutElementContract.ignoresSafeArea, edges)
    }

    /// How every child of the layout comes onto the place the layout gives it, unless the child says its own
    /// (`layoutBody(_:)`).
    ///
    ///     VStack { rows }.layoutBodies(.onChange(response: .milliseconds(320), damping: 0.8))
    ///
    /// `.onChange(response:damping:)` brings a child onto a new place on a spring when the tree changes the layout -
    /// a child added, a size said anew; `.followsLayout(response:damping:)` also when its place moves on a frame, as
    /// a neighbor grows; `.none` stands every child at its place at once. Where a layout says none of them its
    /// children travel under its `motion(_:)`, as before.
    public func layoutBodies(_ body: LayoutBody) -> Modified {
        setValue(LayoutElementContract.layoutBodies, body)
    }
}

extension LayoutElement {
    /// Runs once as the keyboard focus enters or leaves this layout. Moving between its descendants
    /// keeps the focus inside. A surrounding editor can use this to select its active panel.
    public func onFocusWithinChanged(_ handler: @escaping @MainActor (Bool) throws -> Void) -> Modified {
        onEvent(LayoutElementContract.focusWithinChanged, handler)
    }

    /// The same observation with an asynchronous handler and a policy for successive changes.
    public func onFocusWithinChanged(policy: GatePolicy, _ handler: @escaping ValueEventHandler<Bool>) -> Modified {
        onEvent(LayoutElementContract.focusWithinChanged, policy: policy, handler)
    }

    /// The same observation through a shared gate.
    public func onFocusWithinChanged(gate: Gate, _ handler: @escaping ValueEventHandler<Bool>) -> Modified {
        onEvent(LayoutElementContract.focusWithinChanged, gate: gate, handler)
    }

    /// `letsInputThrough` from a state, `$x`: the host sets each new value as
    /// it stands, and no view is rebuilt for it.
    public func letsInputThrough(_ state: Binding<Bool>) -> Modified {
        twin(LayoutElementContract.letsInputThrough, by: state)
    }

    /// `clipsContent` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func clipsContent(_ state: Binding<Bool>) -> Modified {
        twin(LayoutElementContract.clipsContent, by: state)
    }

    /// `ignoresSafeArea` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func ignoresSafeArea(_ state: Binding<SafeAreaEdges>) -> Modified {
        twin(LayoutElementContract.ignoresSafeArea, carrying: state)
    }
}
