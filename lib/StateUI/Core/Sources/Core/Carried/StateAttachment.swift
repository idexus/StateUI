// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which way a state crosses at an attachment. This library's own.
///
/// Every registration carries one. A caption's text is `.out`, a feed `.in`;
/// a walked property, a field's text and a value a control reports are
/// `.inOut`.
@_spi(Host) public enum StateMode: Int32, Sendable {
    /// The host writes it; nothing this side writes reaches the control.
    case `in` = 0

    /// This side writes it; the host reads nothing back.
    case out = 1

    /// Both, which is what almost everything settable and readable is.
    case inOut = 2
}

/// What a registration is about - which of the host's own doors the value goes
/// through. This library's own.
@_spi(Host) public enum StateKind: Int32, Sendable {
    /// An animated value driving one property of one control.
    case property = 0

    /// Words written into a text property - out onto a caption, and both ways on a
    /// field the user types into, where the typed words land on the state whole.
    case text = 2

    /// The host writes and this side reads: the frame a layout settled on.
    case feed = 3

    /// A value the host sets as it stands - a flag, a count, a number that never
    /// animates - on its own frames. Both ways where the control reports one: a
    /// switch flipped, a choice made.
    case plain = 4
}

/// One property of one element driven to a state: the state itself, which way and through which door.
struct StateRegistration {
    /// Where the value lives - the image a number is issued against.
    let state: HostStorage

    /// The conversion the state is the derived side of, if it is one.
    var conversion: Conversion? = nil

    /// Which way it crosses.
    let mode: StateMode

    /// Which door the value goes through.
    let kind: StateKind

    /// What the host reads the lanes as - the value's own type says; nil for text, which has none.
    let laneKind: LaneKind?

    /// Which of the view's values this is, which `.inherited` is resolved against.
    let values: MotionValues

    /// The value as this side reads it now, the read noted as a build's; nil where nothing can.
    var current: (() -> StateCarried)? = nil

    /// What sends the state somewhere for a movement an aim sent to the property.
    let mover: StateMover

    /// The one number of the state the property shows, by its place among the state's lanes: a field that is
    /// an axis of a state of several numbers. Nil where the property shows the state whole.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    var lane: Int? = nil
}

/// The state behind a property, as a movement sent to that property reaches it: the binding's own road, so a
/// conversion's way back, the state's refusal and the rule declared for it all hold.
/// Design: docs/design/core/acts.md#a-movement-sent-to-a-property
@MainActor
struct StateMover {
    /// Sends the state to `value` - the key's own value, and as it crosses for a state of another type - under
    /// `motion`, `.inherited` for the state's rule.
    let move: (_ value: Any, _ crossing: PropValue?, _ motion: Motion) -> MotionRun

    /// Stops the state's movement where it stands, the state taking that value first: thrown where it will not.
    let stop: () throws -> Void

    /// Which field the state is, as it stands now: what a reading of the property is weighed against.
    let field: () -> FieldIdentity

    /// The states the state is worked out of, where it is a conversion's result.
    let sources: () -> [AnyObject]

    /// What moves the state `state` lends, the host walking it.
    init<Value: Walked>(walking state: Binding<Value>) {
        move = { value, crossing, motion in
            guard let target = Self.value(Value.self, of: value, crossing) else {
                return MotionRun(ended: .notStarted(.unsupportedValue))
            }
            return motion.kind == .inherited ? state.journey.move(to: target) : state.journey.move(to: target, motion)
        }
        stop = { try state.journey.halt() }
        field = { state.field }
        sources = { state.storage.conversion?.chain.flatMap(\.sources) ?? [] }
    }

    /// What moves `field`, a number that is an axis of its owner: the owner's movement with that number alone
    /// sent on, and a stop of that number alone.
    init(axis field: Binding<Double>) {
        move = { value, _, motion in
            guard let target = value as? Double else { return MotionRun(ended: .notStarted(.unsupportedValue)) }
            guard let axis = field.ownedAxis(), let lane = axis.lane else {
                return MotionRun(ended: .notStarted(.noReceiver))
            }
            return axis.owner.move(
                lane: lane, to: target, under: motion.kind == .inherited ? nil : motion, entry: .journey)
        }
        stop = {
            guard let axis = field.ownedAxis(), let lane = axis.lane else { return }
            try axis.owner.halt(lane: lane)
        }
        self.field = { field.field }
        sources = { [] }
    }

    /// What moves the state `state` lends where the host carries it as it stands: put there at once, with no
    /// way between the two values - and the first reason that holds is the one answered.
    init<Value: StateValue>(putting state: Binding<Value>) {
        move = { value, crossing, motion in
            guard let target = Self.value(Value.self, of: value, crossing) else {
                return MotionRun(ended: .notStarted(.unsupportedValue))
            }
            guard state.storage.admits(target) else { return MotionRun(ended: .notStarted(.invalidDestination)) }

            let why: MotionImmediateReason = state.wrappedValue == target
                ? .alreadyAtDestination : motion.kind == .none ? .motionDisabled : .notInterpolated
            if let conversion = state.storage.conversion {
                switch conversion.writeBack(target, origin: .program) {
                case .landed: break
                case .readOnly: return MotionRun(ended: .notStarted(.readOnlyDerived))
                case .refused(let why):
                    complain(why)
                    return MotionRun(ended: .notStarted(.invalidDestination))
                }
            } else {
                state.wrappedValue = target
            }
            return MotionRun(ended: .reached(.immediate(why)))
        }
        stop = {}
        field = { state.field }
        sources = { state.storage.conversion?.chain.flatMap(\.sources) ?? [] }
    }

    /// `value` as the state's own type: itself, or - a key of another type than the state's, a material sent to
    /// a state of a color - what crossed read back as that type.
    private static func value<Value>(_: Value.Type, of value: Any, _ crossing: PropValue?) -> Value? {
        if let own = value as? Value { return own }
        guard let crossing, let read = Value.self as? any HostRepresentable.Type else { return nil }

        return read.init(propValue: crossing) as? Value
    }
}

/// One registration as a host is handed it: the state by its number, which is
/// what a render compares.
struct StateEntry: Equatable {
    /// The state, by the number the host quotes it back by.
    let number: Int32

    /// Which way it crosses.
    let mode: StateMode

    /// Which of the host's doors the value goes through.
    let kind: StateKind

    /// What the host reads the lanes as; nil for text.
    let laneKind: LaneKind?

    /// The one lane of the state the property shows; nil where it shows the state whole.
    var lane: Int? = nil
}
