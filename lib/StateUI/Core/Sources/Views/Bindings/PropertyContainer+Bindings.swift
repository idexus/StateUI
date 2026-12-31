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
    public func setValue<Owner: WornContract, Value: HostRepresentable & LaneValue>(
        _ property: ElementProperty<Owner, Value>,
        on state: Binding<Value>,
        as passage: StatePassage<Value>
    ) -> Modified {
        guard WornMembers.takes(node.writtenContract, property) else { return modified { _ in } }
        return setValue(property.token, on: state, direction: passage.direction, door: passage.door)
    }

    /// The same, for text: the host writes the words as the state changes,
    /// and `.twoWay` lands what the user types on the state whole.
    ///
    /// - Parameters:
    ///   - property: the member, written with its contract.
    ///   - state: the state, `$x`.
    ///   - passage: how the words cross - `.oneWay` or `.twoWay`.
    /// - Returns: the element, with the registration on it.
    public func setValue<Owner: WornContract>(
        _ property: ElementProperty<Owner, String>,
        on state: Binding<String>,
        as passage: StatePassage<String>
    ) -> Modified {
        guard WornMembers.takes(node.writtenContract, property) else { return modified { _ in } }
        return setValue(property.token, on: state, direction: passage.direction)
    }

    /// The same, for a value the host can animate - a number, a color, a
    /// thickness, a point. `.animated`, the host animates the property on the
    /// state's channel, so `$stars.motionChannel?.move(to: 5)` moves it; any
    /// other passage carries the value as it stands.
    ///
    ///     func rating(_ state: Binding<Double>) -> Modified {
    ///         setValue(RatingBarContract.rating, on: state, as: .animated)
    ///     }
    ///
    /// - Parameters:
    ///   - property: the member, written with its contract.
    ///   - state: the state, `$x`.
    ///   - passage: how the value crosses - `.animated`, `.oneWay`, `.twoWay` or `.feed`.
    /// - Returns: the element, with the registration on it.
    public func setValue<Owner: WornContract, Value: HostRepresentable & ChannelValue>(
        _ property: ElementProperty<Owner, Value>,
        on state: Binding<Value>,
        as passage: StatePassage<Value>
    ) -> Modified {
        guard WornMembers.takes(node.writtenContract, property) else { return modified { _ in } }
        return setValue(property.token, on: state, direction: passage.direction, door: passage.door)
    }
}

extension PropertyContainer {
    /// Carries a property from a state by its token - what the typed
    /// `setValue(_:on:as:)` and every driven modifier are written over.
    func setValue<Value: LaneValue>(
        _ property: PropertyKey,
        on state: Binding<Value>,
        direction: AttachmentDirection,
        door: AttachmentDoor
    ) -> Modified {
        register(property, on: state, direction: direction, door: door, laneKind: Value.laneKind)
    }

    /// Carries a text property from a state by its token, through the host's one door for words.
    func setValue(_ property: PropertyKey, on state: Binding<String>, direction: AttachmentDirection) -> Modified {
        register(property, on: state, direction: direction, door: .text, laneKind: nil)
    }

    /// The registration both are written over.
    /// Design: docs/design/views/bindings.md#the-image-never-the-value
    private func register<Value: CarriedValue>(
        _ property: PropertyKey,
        on state: Binding<Value>,
        direction: AttachmentDirection,
        door: AttachmentDoor,
        laneKind: LaneKind?
    ) -> Modified {
        // The image, never the value: nothing is read at build. A feed is the host's to write, and stands
        // beside no channel image.
        guard !(door == .feed && state.storage.imageIsChannel), let image = state.image else {
            complain("`\(property.name)` was fed into a state the host animates. Feed a state of its own.")
            return modified { _ in }
        }
        if image.door == nil { image.door = door }

        state.storage.wearThemedPair()

        return modified {
            $0.takesOver(property)
            $0.driven[property] = StateAttachment(
                state: image,
                conversion: state.conversion,
                direction: direction,
                door: door,
                laneKind: laneKind,
                values: property.facts.moves.union(Value.moving),
                current: { state.wrappedValue.carried(in: .current) },
                write: direction == .inOut ? { Value(carried: $0).map { state.put($0, origin: .choice) } ?? false } : nil,
                driving: DrivingState(state))
        }
    }

    /// The same for a value the host can animate, by its token: `.property`
    /// carries it on its channel, any other kind as itself.
    func setValue<Value: ChannelValue>(
        _ property: PropertyKey,
        on state: Binding<Value>,
        direction: AttachmentDirection,
        door: AttachmentDoor
    ) -> Modified {
        if door == .animated, let worn = onItsOwnersLane(property, state, direction: direction) { return worn }

        guard door == .animated else {
            guard !(door == .feed && state.storage.imageIsChannel), let image = state.image else {
                complain("`\(property.name)` was fed into a state the host animates. Feed a state of its own.")
                return modified { _ in }
            }
            if image.door == nil { image.door = door }

            state.storage.wearThemedPair()

            return setValue(property, onImage: image, direction: direction, door: door,
                            moving: Value.moving, laneKind: Value.laneKind, conversion: state.conversion,
                            driving: DrivingState(state))
        }

        guard let image = state.storage.channelImage() else {
            complain("`\(property.name)` was handed a state the host feeds, which it cannot animate. Hand it a "
                + "state of its own.")
            return modified { _ in }
        }

        state.storage.wearThemedPair()

        return setValue(property, onImage: image, direction: direction, door: door,
                        moving: ChannelLanes<Value>.moving, laneKind: Value.laneKind, conversion: state.conversion,
                        driving: DrivingState(state))
    }

    /// The same registration over an image already made; `moving` says which
    /// lanes the value animates in - a channel's, for a carried `Double`.
    func setValue(
        _ property: PropertyKey,
        onImage image: CarriedImage,
        direction: AttachmentDirection,
        door: AttachmentDoor,
        moving: MotionValues,
        laneKind: LaneKind,
        conversion: Conversion? = nil,
        driving: DrivingState
    ) -> Modified {
        modified {
            $0.takesOver(property)
            $0.driven[property] = StateAttachment(
                state: image,
                conversion: conversion,
                direction: direction,
                door: door,
                laneKind: laneKind,
                values: property.facts.moves.union(moving),
                driving: driving)
        }
    }

    /// The registration of a field that is an axis of a state of several numbers: its owner's image and the
    /// field's lane on it - asked before the field's own storage is reached, which would make it a source and
    /// a channel of its own. Nil for any other state.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    private func onItsOwnersLane<Value: ChannelValue>(
        _ property: PropertyKey, _ state: Binding<Value>, direction: AttachmentDirection
    ) -> Modified? {
        guard let field = state as? Binding<Double>, let axis = field.ownedAxis(), let lane = axis.lane,
              let image = axis.consumed.image()
        else { return nil }

        return modified {
            $0.takesOver(property)
            $0.driven[property] = StateAttachment(
                state: image,
                direction: direction,
                door: .animated,
                laneKind: Double.laneKind,
                values: property.facts.moves.union(ChannelLanes<Double>.moving),
                driving: DrivingState(axis: field),
                lane: lane)
        }
    }

    /// A property the host animates from a state - what every binding twin of
    /// an animatable value, a slider's thumb and a scroller's offset are
    /// written over.
    /// Design: docs/design/views/bindings.md#binding-twins
    func animated<Value: ChannelValue>(_ property: PropertyKey, by state: Binding<Value>) -> Modified {
        if let worn = onItsOwnersLane(property, state, direction: .inOut) { return worn }

        guard let image = state.storage.channelImage() else {
            complain("`\(property.name)` was handed a state the host feeds, which it cannot animate. Hand it a "
                + "state declared for it.")
            return modified { _ in }
        }

        state.storage.wearThemedPair()

        return setValue(property, onImage: image, direction: .inOut, door: .animated,
                        moving: ChannelLanes<Value>.moving, laneKind: Value.laneKind, conversion: state.conversion,
                        driving: DrivingState(state))
    }

    /// A property the host sets as the state's value stands, with no animation;
    /// `.inOut` where the control reports it back, as a switch does.
    func plain<Value: LaneValue>(_ property: PropertyKey, by state: Binding<Value>, direction: AttachmentDirection = .out) -> Modified {
        setValue(property, on: state, direction: direction, door: .plain)
    }

    /// Text the host writes into a property as the state changes; `.inOut`
    /// where the user types into it.
    func words(_ property: PropertyKey, by state: Binding<String>, direction: AttachmentDirection = .out) -> Modified {
        setValue(property, on: state, direction: direction)
    }

    /// A value modifier's binding twin over a member of the type its contract declares: the host animates the value
    /// where the member travels, and sets it as it stands where it does not - the contract decides, so a twin never
    /// disagrees with the value it twins.
    /// Design: docs/design/views/bindings.md#binding-twins
    func twin<Owner: WornContract, Value: ChannelValue & HostRepresentable>(
        _ property: ElementProperty<Owner, Value>,
        by state: Binding<Value>
    ) -> Modified {
        property.travels ? animated(property.token, by: state) : plain(property.token, by: state)
    }

    /// A twin over a value no host animates: set as it stands.
    func twin<Owner: WornContract, Value: LaneValue & HostRepresentable>(
        _ property: ElementProperty<Owner, Value>,
        by state: Binding<Value>
    ) -> Modified {
        plain(property.token, by: state)
    }

    /// A twin whose state carries another type than its member's - a color into a material, a radius into its
    /// corners: animated where the member travels and the value can be.
    func twin<Owner: WornContract, Member, Value: ChannelValue>(
        _ property: ElementProperty<Owner, Member>,
        carrying state: Binding<Value>
    ) -> Modified {
        property.travels ? animated(property.token, by: state) : plain(property.token, by: state)
    }

    /// A twin carrying another type than its member's that no host animates: set as it stands.
    func twin<Owner: WornContract, Member, Value: LaneValue>(
        _ property: ElementProperty<Owner, Member>,
        carrying state: Binding<Value>
    ) -> Modified {
        plain(property.token, by: state)
    }

    /// `words(_:by:direction:)` over a text member.
    func words<Owner: WornContract>(
        _ property: ElementProperty<Owner, String>,
        by state: Binding<String>,
        direction: AttachmentDirection = .out
    ) -> Modified {
        words(property.token, by: state, direction: direction)
    }
}

extension ElementView {
    /// `isOpen` from a state, both ways: the host opens and closes as the state stands, and the user's opening and
    /// closing come back into it as the platform raises them.
    /// Design: docs/design/views/bindings.md#binding-twins
    func opening<Owner: WornContract>(
        _ property: ElementProperty<Owner, Bool>, by state: Binding<Bool>,
        opened: ElementEvent<Owner, Void>, closed: ElementEvent<Owner, Void>
    ) -> Self {
        twin(property, carrying: state).modified {
            $0.addHandler(opened.token, binding: property.token) { if !state.wrappedValue { state.wrappedValue = true } }
            $0.addHandler(closed.token, binding: property.token) { if state.wrappedValue { state.wrappedValue = false } }
        }
    }
}
