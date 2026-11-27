// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an engine sampling one number of a state of several follows. The state's own watch moves when any of its
/// numbers does; this one moves when this number's value, destination or speed did, so another axis moving alone
/// is no reason to run.
/// Design: docs/design/core/channels.md#an-engines-samples
@MainActor
final class LaneWatch: EngineWatch {
    private weak var owner: (any AxisOwner)?
    private let lane: Int

    /// The number's part of the sample as it was last asked for, and how often it has changed.
    private var seen: ChannelSample?
    private var revision = 0

    init(of owner: any AxisOwner, lane: Int) {
        self.owner = owner
        self.lane = lane
    }

    /// The number's part of the channel's last word; nil with no channel, no word yet, or no such lane.
    var sample: ChannelSample? { owner?.shownChannel?.sample?.lane(lane) }

    /// Asked as the board decides whether the engine has a reason: it moves where the number's part changed,
    /// came or went since it was last asked.
    var stamp: Int {
        let now = sample
        if now != seen {
            seen = now
            revision &+= 1
        }
        return revision
    }

    var reports: Int { 0 }
}

extension ChannelSample {
    /// One number's part of the sample; nil past its lanes.
    func lane(_ lane: Int) -> ChannelSample? {
        guard value.indices.contains(lane), destination.indices.contains(lane), velocity.indices.contains(lane)
        else { return nil }

        return ChannelSample(value: [value[lane]], destination: [destination[lane]], velocity: [velocity[lane]])
    }
}
