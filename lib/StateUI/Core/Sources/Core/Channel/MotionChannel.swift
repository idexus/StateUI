// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/channels.md#a-bindings-channel
/// The channel a state is shown on, as its movement is commanded - reached as
/// `$width.motionChannel` while a view shows the state.
///
///     Button("Wider").onClicked(policy: .cancelPrevious) {
///         guard let channel = $width.motionChannel else { return }
///         let run = try channel.move(to: 200, .eased(.milliseconds(260)))
///         guard case .reached = try await run.result() else { return }
///         try channel.move(to: 140)
///     }
///     Button("Stop").onClicked { try $width.motionChannel?.stop() }
///
/// Every view showing the state travels together, whichever of them the
/// command was written beside. The handle stands for the channel it was taken
/// on and keeps nothing alive: kept past the state's last consumer - a view
/// showing it, an engine sampling it - it refuses and writes nothing, and the
/// channel the state has once it is consumed again is asked for again.
@MainActor
public struct MotionChannel<Value: ChannelValue> {
    /// The state's storage - a field's source - known weakly; nil for a field that is an axis of its owner.
    private weak var source: State<Value>.Storage?

    /// The owner of the axis the handle is of, known weakly, and the axis's place among its numbers.
    private weak var owner: (any AxisOwner)?
    private let lane: Int?

    /// Which of the host's channels for the state the handle was taken on.
    private let opened: Int

    /// The channel `source` moves on; nil where nothing consumes it.
    init?(of source: State<Value>.Storage) {
        guard let image = source.shownChannel else { return nil }

        self.source = source
        lane = nil
        opened = image.generation
    }

    /// The channel of the number on `lane` of `owner`; nil where nothing consumes the owner.
    init?(axis owner: any AxisOwner, lane: Int) where Value == Double {
        guard let image = owner.shownChannel else { return nil }

        self.owner = owner
        self.lane = lane
        opened = image.generation
    }

    /// Sends the state there under the law declared for it - now, before the
    /// next line runs - and answers the movement, whose `result()` waits for
    /// how it ends.
    ///
    ///     try $width.motionChannel?.move(to: 200)
    ///
    /// The destination is the state's value at once. A destination the state
    /// refuses, or a conversion's result with no way back, is answered
    /// `.notStarted` with nothing written - and so is a handle kept past the
    /// channel it was taken on, as `.notStarted(.noConsumer)`.
    ///
    /// - Parameter target: where to send it.
    /// - Returns: the movement, to await its result or leave going.
    /// - Throws: `CancellationError` in a run that was superseded, and
    ///   `StateUIError.notPerformed` while the application's host is closing,
    ///   from a conversion's arithmetic, or from the arithmetic that works a
    ///   frame out - an engine, a layout's placements, where it is said too -
    ///   nothing is written.
    @discardableResult
    public func move(to target: Value) throws -> MotionRun {
        try send(to: target, under: nil)
    }

    /// Sends the state there under `law`, which is this movement's alone.
    ///
    ///     let run = try channel.move(to: 200, .eased(.milliseconds(260), curve: .backOut))
    ///     guard case .reached = try await run.result() else { return }
    ///
    /// - Parameters:
    ///   - target: where to send it.
    ///   - law: the motion to travel under - `.none` to arrive at once,
    ///     `.inherited` for the law declared for the state.
    /// - Returns: the movement, to await its result or leave going.
    /// - Throws: as `move(to:)` does.
    @discardableResult
    public func move(to target: Value, _ law: MotionLaw) throws -> MotionRun {
        try send(to: target, under: law.kind == .inherited ? nil : law)
    }

    /// Stops the state's movement where the host shows it: the state takes
    /// that value first, and whoever waits on the movement hears `.stopped`.
    /// A state at rest is left as it is, and nothing is written.
    ///
    ///     try $width.motionChannel?.stop()
    ///
    /// - Throws: `StateUIError.notPerformed` where the state refuses the
    ///   value it stands at, the handle's channel is gone, the application's
    ///   host is closing, or a conversion's arithmetic or the arithmetic that
    ///   works a frame out sent it - the movement goes on - and
    ///   `CancellationError` in a run that was superseded.
    public func stop() throws {
        try Self.admit("stop")
        let gone = StateUIError.notPerformed(
            act: "stop", reason: "the channel this handle was taken on is gone; ask the binding for its channel again")

        if let lane {
            guard let owner, owner.shownChannel?.generation == opened else { throw gone }
            return try owner.halt(lane: lane)
        }
        source?.catchUpWithItsModel()
        guard let source, source.shownChannel?.generation == opened else { throw gone }
        try Binding(over: source).halt()
    }

    /// The state's own movement, where the channel the handle was taken on still stands.
    private func send(to target: Value, under law: MotionLaw?) throws -> MotionRun {
        try Self.admit("move")

        if let lane {
            guard let owner, owner.shownChannel?.generation == opened, let number = target as? Double else {
                return MotionRun(ended: .notStarted(.noConsumer))
            }
            return owner.move(lane: lane, to: number, under: law)
        }
        source?.catchUpWithItsModel()
        guard let source, source.shownChannel?.generation == opened else {
            return MotionRun(ended: .notStarted(.noConsumer))
        }
        return Binding(over: source).send(to: target, under: law)
    }

    /// Whether a command is taken at all, before the channel is looked at: thrown in a superseded run, while
    /// the application's host is closing, from a conversion's arithmetic, which may be worked out again, and from
    /// the arithmetic that works a frame out - an engine, a layout's placements - where it is said too: such a
    /// closure throws nothing, so a refusal alone would pass unseen.
    private static func admit(_ act: String) throws {
        guard HandlerRun.admits(act == "stop" ? "a stop" : "a movement") else { throw CancellationError() }
        guard HostTeardown.current == nil else {
            throw StateUIError.notPerformed(act: act, reason: "the application's host is closing")
        }
        guard !ConversionScope.running else {
            throw StateUIError.notPerformed(act: act, reason: "a conversion's arithmetic commands no channel")
        }
        if let place = FrameArithmetic.running {
            complain("A channel was commanded from \(place.said), which works a frame out. A handler commands a "
                + "channel; nothing was sent.")
            throw StateUIError.notPerformed(act: act, reason: "\(place.said) commands no channel")
        }
    }
}

extension Binding where Value: ChannelValue {
    /// The channel the borrowed state moves on - a value a channel carries
    /// (`ChannelValue`) alone has one - nil while nothing consumes the state:
    /// no view showing it, no engine or reading sampling it, no hand moving
    /// it. Taking it starts nothing, and a body that takes it is no reader of
    /// anything. A field that is an axis of its state has the channel of that
    /// axis alone: `try $table.zoom.motionChannel?.stop()` leaves the others
    /// travelling - unless an engine animates the state, whose movement is
    /// one: the stop of an axis it moves stops it whole.
    ///
    ///     try $width.motionChannel?.move(to: 200)   // if a view shows the width
    ///     width = 200                               // the width is 200 from here on, shown or not
    public var motionChannel: MotionChannel<Value>? {
        // The axis first: a field's own storage, once reached, is a source and a channel of its own.
        if let field = self as? Binding<Double>, let axis = field.ownedAxis(), let lane = axis.lane {
            return MotionChannel<Double>(axis: axis.owner, lane: lane) as? MotionChannel<Value>
        }
        guard reaches() else { return nil }

        return standingSource.flatMap { MotionChannel(of: $0) }
    }
}
