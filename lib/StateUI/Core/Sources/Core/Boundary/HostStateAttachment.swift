// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One state channel attached to a native property.
@_spi(Host) public struct HostStateAttachment: Equatable, Sendable {
    /// The channel number quoted back to StateUI by a host.
    public let state: Int32

    /// Which direction the value crosses.
    public let direction: AttachmentDirection

    /// Which native-host channel carries the value.
    public let door: AttachmentDoor

    /// What the value's lanes are read as - its type says; nil for text, which has none.
    public let laneKind: LaneKind?

    /// The one lane of the channel the property shows and the user's change of it takes - a field that is an
    /// axis of a state of several numbers; nil where the property shows the state whole.
    public let lane: Int?

    /// One attachment between a state channel and a native property.
    public init(state: Int32, direction: AttachmentDirection, door: AttachmentDoor, laneKind: LaneKind?, lane: Int? = nil) {
        self.state = state
        self.direction = direction
        self.door = door
        self.laneKind = laneKind
        self.lane = lane
    }

    /// The attachment of the same channel whole: what the channel itself is known by, whatever lane a property
    /// showing it wears.
    public var whole: HostStateAttachment {
        lane == nil ? self : HostStateAttachment(state: state, direction: direction, door: door, laneKind: laneKind)
    }
}
