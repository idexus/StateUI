// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A presentation change a render carries to its host: the view it is made at, and the two waiters the host
/// answers - once its writes are applied, and once every movement they started under that view has ended.
/// Design: docs/design/core/channels.md#a-change-and-what-it-started
@_spi(Host) public struct HostPresentationChange: Equatable, Sendable {
    /// Where its view stands: the keys from the root down.
    public let place: [ElementID]

    /// The states a host carries that the change's writes sent somewhere, in ascending order of their numbers: a movement of
    /// the lanes sent, shown under its view, is the change's to wait for.
    public internal(set) var states: [HostSentState]

    /// What it sent that something else sent on before this render: where the change's view shows it, a movement of the
    /// change ended before it set out.
    public internal(set) var sentOn: [HostSentState] = []

    /// The waiter of `PresentationChange.applied()`.
    public let applied: Int

    /// The waiter of `PresentationChange.settled()`.
    public let settled: Int
}

/// A state a host carries that a presentation change's writes sent somewhere: its number, and which lanes of its value.
/// Design: docs/design/core/channels.md#a-change-and-what-it-started
@_spi(Host) public struct HostSentState: Equatable, Sendable {
    /// The state's number.
    public let state: Int32

    /// The lanes sent, the first the lowest bit; every bit where the core tells them not apart.
    public internal(set) var lanes: UInt64

    /// Those of them the host has yet to read, sent by the render itself or by a handler it ran: the run that takes them
    /// there is yet to come.
    public internal(set) var lanesToCome: UInt64 = 0
}
