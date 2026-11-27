// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The host's last report of one channel, as the core keeps it: the lanes of value, destination and speed. It has
/// no time of its own: a channel standing still is the same sample on every frame.
/// Design: docs/design/core/journeys.md#the-sample
struct HostSample: Equatable {
    /// Where each lane stands.
    let value: [Double]

    /// Where the channel is taking each lane.
    let destination: [Double]

    /// Each lane's speed, per second.
    let velocity: [Double]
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
