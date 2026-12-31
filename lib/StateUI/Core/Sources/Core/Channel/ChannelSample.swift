// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The host's last report of one channel, as the core keeps it: the lanes of value, destination and speed. It has
/// no time of its own: a channel standing still is the same sample on every frame.
/// Design: docs/design/core/channels.md#the-sample
@_spi(Host) public struct ChannelSample: Equatable, Sendable {
    /// Where each lane stands.
    let value: [Double]

    /// Where the channel is taking each lane.
    let destination: [Double]

    /// Each lane's speed, per second.
    let velocity: [Double]
}

extension ChannelSample {
    /// The axes on which this sample differs from `before` - every one where there was none, or of another width.
    func axes(changedFrom before: ChannelSample?) -> UInt64 {
        guard let before, before.value.count == value.count else { return ~0 }

        return value.indices.reduce(into: UInt64(0)) { axes, lane in
            if value[lane] != before.value[lane] || destination[lane] != before.destination[lane]
                || velocity[lane] != before.velocity[lane] {
                axes |= CarriedImage.bit(of: lane)
            }
        }
    }
}
