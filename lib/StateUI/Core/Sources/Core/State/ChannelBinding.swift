// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A binding of an animated value, of no named constraint: how a view generic over more than animated values reaches
/// its state's channel where the value is one.
/// Design: docs/design/views/placement-layout.md#the-parameters
@MainActor
protocol ChannelBinding<Value> {
    associatedtype Value

    /// Where the host's channel shows the value - under the hand, where a hand holds it.
    var shown: Value { get }

    /// Where the value is going: the state's own, read without recording.
    var going: Value { get }

    /// Ties `property` of `element` to the state, as a value the host animates.
    func tie<Element: PropertyContainer>(
        _ property: PropertyKey, of element: Element, direction: AttachmentDirection, door: AttachmentDoor
    ) -> Element.Modified
}

// Design: docs/design/core/channels.md#what-a-run-reads
extension Binding: ChannelBinding where Value: ChannelValue {
    var shown: Value {
        let storage = storage
        guard storage.quietChannelImage() != nil, let lanes = storage.channelLanes else { return storage.value }

        return lanes.value
    }

    var going: Value { storage.value }

    func tie<Element: PropertyContainer>(
        _ property: PropertyKey, of element: Element, direction: AttachmentDirection, door: AttachmentDoor
    ) -> Element.Modified {
        element.setValue(property, on: self, direction: direction, door: door)
    }
}
