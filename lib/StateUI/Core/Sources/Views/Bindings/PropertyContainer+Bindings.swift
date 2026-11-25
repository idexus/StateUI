// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ModifiableElement {
    /// Carries one of this element's properties from a state the host keeps,
    /// the state's value being the type the contract declares - how an
    /// application's own control takes a binding for a property. A style
    /// carries no state, so it has no such road.
    ///
    /// - Parameters:
    ///   - property: the member, written with its contract.
    ///   - state: the state, `$x`, of a `@State` or a `@Binding`, or one field of it.
    ///   - passage: how the value crosses - `.oneWay`, `.twoWay` or `.feed`.
    /// - Returns: the element, with the registration on it.
    public func setValue<Owner: WornContract, Value: HostRepresentable & LaneValue, Capability>(
        _ property: ContractProperty<Owner, Value, Capability>,
        on state: Binding<Value>,
        as passage: StatePassage<Value>
    ) -> Modified {
        Wearing.takes(node.declaration, property)
        return setValue(property.token, on: state, mode: passage.mode, kind: passage.kind)
    }

    /// The same, for text: the host writes the words as the state changes,
    /// and `.twoWay` lands what the user types on the state whole.
    ///
    /// - Parameters:
    ///   - property: the member, written with its contract.
    ///   - state: the state, `$x`.
    ///   - passage: how the words cross - `.oneWay` or `.twoWay`.
    /// - Returns: the element, with the registration on it.
    public func setValue<Owner: WornContract, Capability>(
        _ property: ContractProperty<Owner, String, Capability>,
        on state: Binding<String>,
        as passage: StatePassage<String>
    ) -> Modified {
        Wearing.takes(node.declaration, property)
        return setValue(property.token, on: state, mode: passage.mode)
    }

    /// The same, for a value the host can animate - a number, a color, a
    /// thickness, a point. As a `.journey` the host animates the property
    /// along the state's journey, so `$stars.journey.move(to: 5)` moves it;
    /// any other passage carries the value as it stands.
    ///
    ///     func rating(_ state: Binding<Double>) -> Modified {
    ///         setValue(RatingBarContract.rating, on: state, as: .journey)
    ///     }
    ///
    /// - Parameters:
    ///   - property: the member, written with its contract.
    ///   - state: the state, `$x`.
    ///   - passage: how the value crosses - `.journey`, `.oneWay`, `.twoWay` or `.feed`.
    /// - Returns: the element, with the registration on it.
    public func setValue<Owner: WornContract, Value: HostRepresentable & Walked, Capability>(
        _ property: ContractProperty<Owner, Value, Capability>,
        on state: Binding<Value>,
        as passage: StatePassage<Value>
    ) -> Modified {
        Wearing.takes(node.declaration, property)
        return setValue(property.token, on: state, mode: passage.mode, kind: passage.kind)
    }
}

extension PropertyContainer {
    /// Carries a property from a state by its token - what the typed
    /// `setValue(_:on:as:)` and every driven modifier are written over.
    func setValue<Value: LaneValue>(
        _ property: Prop,
        on state: Binding<Value>,
        mode: StateMode,
        kind: StateKind
    ) -> Modified {
        register(property, on: state, mode: mode, kind: kind, laneKind: Value.laneKind)
    }

    /// Carries a text property from a state by its token, through the host's one door for words.
    func setValue(_ property: Prop, on state: Binding<String>, mode: StateMode) -> Modified {
        register(property, on: state, mode: mode, kind: .text, laneKind: nil)
    }

    /// The registration both are written over.
    /// Design: docs/design/views/bindings.md#the-image-never-the-value
    private func register<Value: StateValue>(
        _ property: Prop,
        on state: Binding<Value>,
        mode: StateMode,
        kind: StateKind,
        laneKind: LaneKind?
    ) -> Modified {
        // The image, never the value: nothing is read at build. A feed is the host's to write, and stands
        // beside no journey.
        guard !(kind == .feed && state.storage.journeyed), let image = state.image else {
            complain("`\(property.name)` was fed into a state the host walks. Feed a state of its own.")
            return modified { _ in }
        }
        if image.door == nil { image.door = kind }

        state.storage.wearThemedPair()

        return modified {
            $0.driven[property] = StateRegistration(
                state: image,
                conversion: state.conversion,
                mode: mode,
                kind: kind,
                laneKind: laneKind,
                values: property.facts.moves.union(Value.moving),
                current: { state.wrappedValue.carried(in: .current) },
                mover: StateMover(putting: state))
        }
    }

    /// The same for a value the host can animate, by its token: `.property`
    /// carries it as a journey, any other kind as itself.
    func setValue<Value: Walked>(
        _ property: Prop,
        on state: Binding<Value>,
        mode: StateMode,
        kind: StateKind
    ) -> Modified {
        if kind == .property, let worn = onItsOwnersLane(property, state, mode: mode) { return worn }

        guard kind == .property else {
            guard !(kind == .feed && state.storage.journeyed), let image = state.image else {
                complain("`\(property.name)` was fed into a state the host walks. Feed a state of its own.")
                return modified { _ in }
            }
            if image.door == nil { image.door = kind }

            state.storage.wearThemedPair()

            return setValue(property, onImage: image, mode: mode, kind: kind,
                            moving: Value.moving, laneKind: Value.laneKind, conversion: state.conversion,
                            mover: StateMover(putting: state))
        }

        guard let image = state.journeyImage else {
            complain("`\(property.name)` was handed a state the host feeds, which it cannot walk. Hand it a "
                + "state of its own.")
            return modified { _ in }
        }

        state.storage.wearThemedPair()

        return setValue(property, onImage: image, mode: mode, kind: kind,
                        moving: JourneyLanes<Value>.moving, laneKind: Value.laneKind, conversion: state.conversion,
                        mover: StateMover(walking: state))
    }

    /// The same registration over an image already made; `moving` says which
    /// lanes the value animates in - a journey's, for a carried `Double`.
    func setValue(
        _ property: Prop,
        onImage image: HostStorage,
        mode: StateMode,
        kind: StateKind,
        moving: MotionValues,
        laneKind: LaneKind,
        conversion: Conversion? = nil,
        mover: StateMover
    ) -> Modified {
        modified {
            $0.driven[property] = StateRegistration(
                state: image,
                conversion: conversion,
                mode: mode,
                kind: kind,
                laneKind: laneKind,
                values: property.facts.moves.union(moving),
                mover: mover)
        }
    }

    /// The registration of a field that is an axis of a state of several numbers: its owner's image and the
    /// field's lane on it - asked before the field's own storage is reached, which would make it a source and
    /// a channel of its own. Nil for any other state.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    private func onItsOwnersLane<Value: Walked>(
        _ property: Prop, _ state: Binding<Value>, mode: StateMode
    ) -> Modified? {
        guard let field = state as? Binding<Double>, let axis = field.ownedAxis(), let lane = axis.lane,
              let image = axis.consumer.image()
        else { return nil }

        return modified {
            $0.driven[property] = StateRegistration(
                state: image,
                mode: mode,
                kind: .property,
                laneKind: Double.laneKind,
                values: property.facts.moves.union(JourneyLanes<Double>.moving),
                mover: StateMover(axis: field),
                lane: lane)
        }
    }

    /// A property the host animates from a state - what every binding twin of
    /// an animatable value, a slider's thumb and a scroller's offset are
    /// written over.
    /// Design: docs/design/views/bindings.md#binding-twins
    func journey<Value: Walked>(_ property: Prop, by state: Binding<Value>) -> Modified {
        if let worn = onItsOwnersLane(property, state, mode: .inOut) { return worn }

        guard let image = state.journeyImage else {
            complain("`\(property.name)` was handed a state the host feeds, which it cannot walk. Hand it a "
                + "state declared for it.")
            return modified { _ in }
        }

        state.storage.wearThemedPair()

        return setValue(property, onImage: image, mode: .inOut, kind: .property,
                        moving: JourneyLanes<Value>.moving, laneKind: Value.laneKind, conversion: state.conversion,
                        mover: StateMover(walking: state))
    }

    /// A property the host sets as the state's value stands, with no animation;
    /// `.inOut` where the control reports it back, as a switch does.
    func plain<Value: LaneValue>(_ property: Prop, by state: Binding<Value>, mode: StateMode = .out) -> Modified {
        setValue(property, on: state, mode: mode, kind: .plain)
    }

    /// Text the host writes into a property as the state changes; `.inOut`
    /// where the user types into it.
    func words(_ property: Prop, by state: Binding<String>, mode: StateMode = .out) -> Modified {
        setValue(property, on: state, mode: mode)
    }

    /// A value modifier's binding twin over a member of the type its contract declares: the host walks the value
    /// where the member travels, and sets it as it stands where it does not - the contract decides, so a twin never
    /// disagrees with the value it twins.
    /// Design: docs/design/views/bindings.md#binding-twins
    func twin<Owner: WornContract, Value: Walked & HostRepresentable, Capability>(
        _ property: ContractProperty<Owner, Value, Capability>,
        by state: Binding<Value>
    ) -> Modified {
        property.travels ? journey(property.token, by: state) : plain(property.token, by: state)
    }

    /// A twin over a value no host walks: set as it stands.
    func twin<Owner: WornContract, Value: LaneValue & HostRepresentable, Capability>(
        _ property: ContractProperty<Owner, Value, Capability>,
        by state: Binding<Value>
    ) -> Modified {
        plain(property.token, by: state)
    }

    /// A twin whose state carries another type than its member's - a color into a material, a radius into its
    /// corners: walked where the member travels and the value can be.
    func twin<Owner: WornContract, Member, Value: Walked, Capability>(
        _ property: ContractProperty<Owner, Member, Capability>,
        carrying state: Binding<Value>
    ) -> Modified {
        property.travels ? journey(property.token, by: state) : plain(property.token, by: state)
    }

    /// A twin carrying another type than its member's that no host walks: set as it stands.
    func twin<Owner: WornContract, Member, Value: LaneValue, Capability>(
        _ property: ContractProperty<Owner, Member, Capability>,
        carrying state: Binding<Value>
    ) -> Modified {
        plain(property.token, by: state)
    }

    /// `words(_:by:mode:)` over a text member.
    func words<Owner: WornContract, Capability>(
        _ property: ContractProperty<Owner, String, Capability>,
        by state: Binding<String>,
        mode: StateMode = .out
    ) -> Modified {
        words(property.token, by: state, mode: mode)
    }
}

extension ElementView {
    /// `isOpen` from a state, both ways: the host opens and closes as the state stands, and the user's opening and
    /// closing come back into it as the platform raises them.
    /// Design: docs/design/views/bindings.md#binding-twins
    func opening<Owner: WornContract, Capability>(
        _ property: ContractProperty<Owner, Bool, Capability>, by state: Binding<Bool>,
        opened: ElementEvent<Owner, Void>, closed: ElementEvent<Owner, Void>
    ) -> Self {
        twin(property, carrying: state).modified {
            $0.addHandler(opened.token) { if !state.wrappedValue { state.wrappedValue = true } }
            $0.addHandler(closed.token) { if state.wrappedValue { state.wrappedValue = false } }
        }
    }
}
