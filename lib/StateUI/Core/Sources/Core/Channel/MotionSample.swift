// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a state's value stands on one frame, as the host shows it - what an
/// engine sampling the state is handed.
///
///     .engine(sampling: $turn) { _, turn in
///         let next = min(max(1 - abs(turn.value - place), 0), 1)
///         if opacity != next { opacity = next }
///         return .wait
///     }
///
/// Every field is of the same frame, and so is every sample one run is
/// handed. A sample does not change once handed: the state itself may hold a
/// newer destination by then.
/// Design: docs/design/core/channels.md#an-engines-samples
public struct MotionSample<Value: ChannelValue>: Equatable, Sendable {
    /// Where the value stands on this frame.
    public let value: Value

    /// Where the host was taking it on this frame; a destination written
    /// since is the state's own value already.
    public let destination: Value

    /// How fast it is going: signed amounts a second.
    public let velocity: Value.Velocity

    /// The time of the display's frame, which every sample of one run shares.
    public let time: Duration

    /// Where `law` alone would carry the value from here, going as fast as
    /// it goes: as far as its speed for the law's length over how steeply
    /// the law sets out. Under `.none` it rests where it is; `.inherited`
    /// names no law a sample knows, and answers nil.
    ///
    /// - Parameter law: the law that would carry it.
    /// - Returns: where it would come to rest; nil for `.inherited`.
    /// Design: docs/design/types/motion.md#where-a-throw-reaches
    public func reach(_ law: MotionLaw) -> Value? {
        law.kind == .inherited ? nil : value.reached(under: law, at: Value.velocityLanes(velocity))
    }
}

extension ChannelValue {
    /// Where `law` alone carries this value, its lanes going at `speed` a second; the value itself where the
    /// speed is of another count than its lanes.
    func reached(under law: MotionLaw, at speed: [Double], in theme: ThemeInForce = .standard) -> Self {
        guard case .lanes(let from) = carried(in: theme), from.count == speed.count else { return self }

        let reached = zip(from, speed).map { $0 + MotionLawArithmetic.carried($1, under: law) }
        return Self(carried: .lanes(reached)) ?? self
    }
}

extension ChannelSample {
    /// The sample as an engine is handed it on the frame at `time`, the display clock's milliseconds; nil where
    /// the lanes stand for no value of that type.
    func motion<Value: ChannelValue>(_: Value.Type, at time: Double) -> MotionSample<Value>? {
        guard velocity.count == Value.lanes, let value = Value(carried: .lanes(value)),
              let destination = Value(carried: .lanes(destination))
        else { return nil }

        return MotionSample(
            value: value, destination: destination, velocity: Value.velocity(lanes: velocity),
            time: .microseconds(Int64((time * 1000).rounded())))
    }
}
