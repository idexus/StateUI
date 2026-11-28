// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A channel something mounted consumes with no property showing its state: an engine following it, a reading.
/// Design: docs/design/core/channels.md#a-channels-life
@MainActor
struct ConsumedChannel {
    /// The channel image the host carries the state on, made as the consumer mounts; nil for a value carried itself.
    let image: () -> CarriedImage?

    /// What the host reads the value's lanes as.
    let laneKind: LaneKind

    /// The conversion a derived state is worked out by, which its consumer keeps in the graph as a property does.
    /// Design: docs/design/core/channels.md#the-graph-of-destinations
    let conversion: () -> Conversion?

    /// The consumer of the channel of the state carried on `image`, its lanes read as `laneKind`.
    init(image: @escaping () -> CarriedImage?, laneKind: LaneKind) {
        self.image = image
        self.laneKind = laneKind
        conversion = { nil }
    }

    /// The consumer of the channel of the state `state` lends.
    init<Value: ChannelValue>(of state: Binding<Value>) {
        let storage = state.storage
        // Kept here: the storage knows its conversion weakly, and nothing else holds one made here.
        let made = storage.conversion
        image = { storage.channelImage() }
        laneKind = Value.laneKind
        conversion = { storage.conversion ?? made }
    }
}
