// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a state's value stands on one frame, as the host shows it - every field of the same frame.
/// Design: docs/design/core/journeys.md#the-sample
struct JourneySample<Value: Walked>: Equatable, Sendable {
    /// Where the value stands on this frame.
    let value: Value

    /// Where the host is taking it: the destination it had taken by this frame.
    let destination: Value

    /// How fast it is going, per second, lane by lane.
    let velocity: Value

    /// The time of the display's frame the sample was read on.
    let time: Duration
}

/// The host's last report of one channel, as the core keeps it: the lanes of value, destination and speed. It has
/// no time of its own: a channel standing still is the same sample on every frame.
struct HostSample: Equatable {
    /// Where each lane stands.
    let value: [Double]

    /// Where the channel is taking each lane.
    let destination: [Double]

    /// Each lane's speed, per second.
    let velocity: [Double]

    /// The sample as a value's own type reads it on the frame at `time`; nil where the lanes stand for none.
    func typed<Value: Walked>(_: Value.Type, at time: Double) -> JourneySample<Value>? {
        guard let value = Value(carried: .lanes(value)),
              let destination = Value(carried: .lanes(destination)),
              let velocity = Value(carried: .lanes(velocity))
        else { return nil }

        return JourneySample(
            value: value, destination: destination, velocity: velocity,
            time: .microseconds(Int64((time * 1000).rounded())))
    }
}

extension HostSample {
    /// The axes on which this sample differs from `before` - every one where there was none, or of another width.
    func axes(changedFrom before: HostSample?) -> UInt64 {
        guard let before, before.value.count == value.count else { return ~0 }

        return value.indices.reduce(into: UInt64(0)) { axes, lane in
            if value[lane] != before.value[lane] || destination[lane] != before.destination[lane]
                || velocity[lane] != before.velocity[lane] {
                axes |= HostStorage.bit(of: lane)
            }
        }
    }
}
