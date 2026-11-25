// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One state channel attached to a native property.
@_spi(Host) public struct HostStateBinding: Equatable, Sendable {
    /// The channel number quoted back to StateUI by a host.
    public let state: Int32

    /// Which direction the value crosses.
    public let mode: HostStateMode

    /// Which native-host channel carries the value.
    public let kind: HostStateKind

    /// What the value's lanes are read as - its type says; nil for text, which has none.
    public let laneKind: HostLaneKind?

    /// The one lane of the channel the property shows and the user's change of it takes - a field that is an
    /// axis of a state of several numbers; nil where the property shows the state whole.
    public let lane: Int?

    /// One attachment between a state channel and a native property.
    public init(state: Int32, mode: HostStateMode, kind: HostStateKind, laneKind: HostLaneKind?, lane: Int? = nil) {
        self.state = state
        self.mode = mode
        self.kind = kind
        self.laneKind = laneKind
        self.lane = lane
    }

    /// The attachment of the same channel whole: what the channel itself is known by, whatever lane a property
    /// showing it wears.
    public var whole: HostStateBinding {
        lane == nil ? self : HostStateBinding(state: state, mode: mode, kind: kind, laneKind: laneKind)
    }
}

extension HostStateBinding {
    init(_ entry: StateEntry) {
        state = entry.number
        mode = entry.mode
        kind = entry.kind
        laneKind = entry.laneKind
        lane = entry.lane
    }
}
