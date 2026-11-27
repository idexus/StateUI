// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The lanes of one state's channel as a host reads and reports them: where the value stands, where it is going,
/// how fast, under which law, who waits for it and how often it was stopped.
///
/// A native host uses this representation instead of knowing how StateUI lays
/// a channel out in numeric state lanes. Values are arrays because the same
/// channel may carry a number, point, rectangle, insets or color.
@_spi(Host) public struct HostChannelLanes: Equatable, Sendable {
    /// Where the value stands on the current frame.
    public let value: [Double]

    /// Where the value is going.
    public let destination: [Double]

    /// Its current speed per second, lane by lane.
    public let velocity: [Double]

    /// The law carrying it to the destination.
    public let motion: MotionLaw

    /// The continuation waiting for arrival, or nil when nobody waits.
    public let completion: Int?

    /// How many explicit stops this channel has received.
    public let stopped: UInt64

    /// The complete lanes of a channel, as a host reads them.
    public init(
        value: [Double],
        destination: [Double],
        velocity: [Double],
        motion: MotionLaw,
        completion: Int?,
        stopped: UInt64
    ) {
        self.value = value
        self.destination = destination
        self.velocity = velocity
        self.motion = motion
        self.completion = completion
        self.stopped = stopped
    }
}

/// Which groups of a channel's lanes a host reports back to StateUI.
@_spi(Host) public struct HostChannelLaneGroups: OptionSet, Equatable, Sendable {
    /// The raw option bits.
    public let rawValue: UInt8

    /// The groups its raw option bits name.
    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    /// Where the value currently stands.
    public static let value = HostChannelLaneGroups(rawValue: 1 << 0)

    /// Where the value is going.
    public static let destination = HostChannelLaneGroups(rawValue: 1 << 1)

    /// How fast the value currently moves.
    public static let velocity = HostChannelLaneGroups(rawValue: 1 << 2)

    /// The per-frame report emitted while a host motion is under way.
    public static let frame: HostChannelLaneGroups = [.value, .velocity]

    /// The complete position of a channel when it is aimed, stopped or landed.
    public static let position: HostChannelLaneGroups = [.value, .destination, .velocity]
}
