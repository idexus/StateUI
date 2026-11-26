// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One number of a state the host walks: the state's own where it is one number, and a field that is an axis of
/// a state of several its owner's lane - one channel for the layout on the whole and what moves the field.
/// Design: docs/design/core/state.md#a-field-that-is-an-axis
@MainActor
struct StateAxis {
    /// The state the number is of: the owner's storage.
    let state: ObjectIdentifier

    /// The image the host carries that state on as a journey, made as its consumer mounts.
    let consumer: JourneyConsumer

    /// The number, from the state's value, and its place among the state's lanes; no place where it is a field
    /// of a state of several numbers whose axes do not name it - nothing the host walks.
    let keyPath: AnyKeyPath
    let lane: Int?

    /// The state's storage, as what moves one of its numbers.
    let owner: any AxisOwner
}

/// A storage whose value is several numbers the host walks a lane each.
@MainActor
protocol AxisOwner: AnyObject {
    /// The place of the number `keyPath` reaches among the value's axes; nil where it is none of them.
    func lane(of keyPath: AnyKeyPath) -> Int?

    /// The consumer of the state's channel, whatever number of it is moved.
    var axisConsumer: JourneyConsumer { get }

    /// The image the host shows the state's journey on, while it has a channel there.
    var shownChannel: HostStorage? { get }

    /// What an engine sampling the number on `lane` follows: one object a lane while the state stands.
    func laneWatch(_ lane: Int) -> LaneWatch

    /// The part the number on `lane` is, as a binding of that field lends it; nil past the value's axes.
    func axisIdentity(_ lane: Int) -> PartIdentity?

    /// Sends the number on `lane` to `value` under `motion` - the state's law where nil - and leaves the
    /// others where they are going: the state's own movement, with that number alone changed.
    func move(lane: Int, to value: Double, under motion: MotionLaw?, entry: MovementEntry) -> MotionRun

    /// Stops the number on `lane` where it stands, the state taking that value first.
    func halt(lane: Int) throws
}

extension AxisOwner {
    /// The place among the value's axes of the part `part`; nil where it is none of them.
    func lane(of part: PartIdentity) -> Int? {
        part.properties.flatMap(lane(of:))
    }
}

extension State.Storage: AxisOwner where Value: LayoutParameters {
    func lane(of keyPath: AnyKeyPath) -> Int? {
        Value.axes.firstIndex { $0 == keyPath }
    }

    var axisConsumer: JourneyConsumer {
        JourneyConsumer(image: { [self] in carryAsJourney() }, laneKind: Value.laneKind)
    }

    func laneWatch(_ lane: Int) -> LaneWatch {
        if let made = laneWatches[lane] { return made }

        let made = LaneWatch(of: self, lane: lane)
        laneWatches[lane] = made
        return made
    }

    func axisIdentity(_ lane: Int) -> PartIdentity? {
        guard Value.axes.indices.contains(lane) else { return nil }

        return PartIdentity().stepping(AnyHashable(Value.axes[lane] as AnyKeyPath))
    }

    func move(lane: Int, to value: Double, under motion: MotionLaw?, entry: MovementEntry) -> MotionRun {
        guard Value.axes.indices.contains(lane) else { return MotionRun(ended: .notStarted(.noReceiver)) }

        // Where the state is going, with that number sent elsewhere: the lanes it changes are the journey.
        var target = journeyLanes?.destination ?? self.value
        target[keyPath: Value.axes[lane]] = value

        return Journey(of: Binding(over: self)).send(to: target, under: motion, entry: entry, axis: lane)
    }

    func halt(lane: Int) throws {
        try Journey(of: Binding(over: self)).halt([lane])
    }
}

extension Binding where Value == Double {
    /// The number of a carried state this binding is: a field of a state of several numbers that state's, on the
    /// lane its axes give it, and anything else the binding's own state.
    var axis: StateAxis {
        if let owned = ownedAxis() { return owned }

        let storage = storage
        return StateAxis(
            state: ObjectIdentifier(storage), consumer: JourneyConsumer(of: journey), keyPath: \Double.self,
            lane: Double.axes.firstIndex(of: \.self), owner: storage)
    }
}
