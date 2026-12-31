// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which way a state crosses at an attachment. This library's own.
///
/// Every registration carries one. A caption's text is `.out`, a feed `.in`;
/// an animated property, a field's text and a value a control reports are
/// `.inOut`.
@_spi(Host) public enum AttachmentDirection: Int32, Sendable {
    /// The host writes it; nothing this side writes reaches the control.
    case `in` = 0

    /// This side writes it; the host reads nothing back.
    case out = 1

    /// Both, which is what almost everything settable and readable is.
    case inOut = 2
}

/// What a registration is about - which of the host's own doors the value goes
/// through. This library's own.
@_spi(Host) public enum AttachmentDoor: Int32, Sendable {
    /// An animated value driving one property of one control.
    case animated = 0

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
struct StateAttachment {
    /// Where the value lives - the image a number is issued against.
    let state: CarriedImage

    /// The conversion the state is the derived side of, if it is one.
    var conversion: Conversion? = nil

    /// Which way it crosses.
    let direction: AttachmentDirection

    /// Which door the value goes through.
    let door: AttachmentDoor

    /// What the host reads the lanes as - the value's own type says; nil for text, which has none.
    let laneKind: LaneKind?

    /// Which of the view's values this is, which `.inherited` is resolved against.
    let values: MotionValues

    /// The value as this side reads it now, the read noted as a build's; nil where nothing can.
    var current: (() -> CarriedForm)? = nil

    /// Takes the user's choice made on a menu's entry standing for the control; answers whether the state took it. Nil where
    /// the property crosses one way.
    /// Design: docs/design/views/builders.md#a-toggle-in-a-menu-or-on-a-bar
    var write: ((CarriedForm) -> Bool)? = nil

    /// Which state drives the property, as a reading of the property knows it.
    let driving: DrivingState

    /// The one lane of the state the property shows - a field that is an axis; nil where it shows it whole.
    /// Design: docs/design/core/state.md#a-field-that-is-an-axis
    var lane: Int? = nil
}

extension StateAttachment {
    /// Whether this tie is `other` as a carry weighs it: the same state, on the same lane, through the same door
    /// and way, for the same values - and no conversion between, whose arithmetic nothing compares. What it reads
    /// now, how it writes and which field drives it follow from the state, the lane and the way.
    /// Design: docs/design/core/identity-and-diffing.md#what-the-parent-wrote
    func ties(alike other: StateAttachment) -> Bool {
        state === other.state && lane == other.lane && direction == other.direction && door == other.door
            && laneKind == other.laneKind && values == other.values && conversion == nil && other.conversion == nil
    }
}

/// The state driving a property, as a reading of it knows it: one into its field or its sources feeds itself.
/// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows
@MainActor
struct DrivingState {
    /// Which field the state is, as it stands now.
    let field: () -> FieldIdentity

    /// The states the state is worked out of, where it is a conversion's result.
    let sources: () -> [AnyObject]

    /// Every field a choice made on the state writes into, as they stand now: another where a model was replaced.
    var choiceFields: [FieldIdentity] {
        [field()] + sources().compactMap { ($0 as? any AnyStateStorage)?.fieldLent }
    }

    init<Value>(_ state: Binding<Value>) {
        field = { state.field }
        sources = { state.standingSource?.conversion?.chain.flatMap(\.sources) ?? [] }
    }

    init(axis field: Binding<Double>) {
        self.field = { field.field }
        sources = { [] }
    }
}
