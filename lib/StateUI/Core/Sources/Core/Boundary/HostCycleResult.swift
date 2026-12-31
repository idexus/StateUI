// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The result of advancing one native-host clock.
@_spi(Host) public struct HostCycleResult: Equatable, Sendable {
    /// Complete values for the state channels changed by this cycle.
    public let changes: [HostStateChange]

    /// Whether an engine has a reason to run next cycle.
    public let continues: Bool

    /// The movements an engine of the application finished in this cycle: the host answers each once it has
    /// shown the frame (`HostBoundary.complete(_:as:)`).
    public let finished: [HostFinishedMotion]

    /// The layouts whose program was worked out in this cycle, by their slots, in the order they ran: the host
    /// reads where each one's children stand now.
    /// Design: docs/design/core/layout-program.md#what-runs-it-again
    public let stirred: [UInt64]
}

/// A movement an engine of the application ended, for the host to answer after it presents.
@_spi(Host) public struct HostFinishedMotion: Equatable, Sendable {
    /// The waiter to answer.
    public let completion: Int

    /// How the movement ended.
    public let result: HostMotionResult
}

/// One state value published by a completed host cycle.
@_spi(Host) public struct HostStateChange: Equatable, Sendable {
    /// The state channel whose value changed.
    public let state: Int32

    /// The lanes that changed, or every bit where the value's length changed.
    public let changed: UInt64

    /// The complete value after the cycle.
    public let value: CarriedForm

    /// Whether the value is another model's now: every animation of the state ends unanswered and every hand
    /// holding it lets go, whatever the hand's own policy says of a program's write.
    public let renewed: Bool

    /// The number of the crossing that brought it, by which a presentation change knows what it sent; nil where nobody asks.
    public let crossing: Int?

    /// One sparse state change published at the end of a host cycle.
    public init(state: Int32, changed: UInt64, value: CarriedForm, renewed: Bool = false, crossing: Int? = nil) {
        self.state = state
        self.changed = changed
        self.value = value
        self.renewed = renewed
        self.crossing = crossing
    }
}
