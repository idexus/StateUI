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

    /// Which state drives the property, as a reading of the property knows it.
    let driving: DrivingState

    /// The one lane of the state the property shows - a field that is an axis; nil where it shows it whole.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    var lane: Int? = nil
}

extension StateRegistration {
    /// Whether this tie is `other` as a carry weighs it: the same state, on the same lane, through the same door
    /// and way, for the same values - and no conversion between, whose arithmetic nothing compares. What it reads
    /// now and which field drives it follow from the state and the lane.
    /// Design: docs/design/core/identity-and-diffing.md#what-the-parent-wrote
    func ties(alike other: StateRegistration) -> Bool {
        state === other.state && lane == other.lane && mode == other.mode && kind == other.kind
            && laneKind == other.laneKind && values == other.values && conversion == nil && other.conversion == nil
    }
}

/// The state driving a property, as a reading of it knows it: one into its field or its sources feeds itself.
/// Design: docs/design/core/journeys.md#a-reading-of-what-a-view-shows
@MainActor
struct DrivingState {
    /// Which field the state is, as it stands now.
    let field: () -> FieldIdentity

    /// The states the state is worked out of, where it is a conversion's result.
    let sources: () -> [AnyObject]

    init<Value>(_ state: Binding<Value>) {
        field = { state.field }
        sources = { state.storage.conversion?.chain.flatMap(\.sources) ?? [] }
    }

    init(axis field: Binding<Double>) {
        self.field = { field.field }
        sources = { [] }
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
