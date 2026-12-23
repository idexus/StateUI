// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A presentation change a render carries to its host: the view it is made at, and the two waiters the host
/// answers - once its writes are applied, and once every movement they started under that view has ended.
/// Design: docs/design/core/channels.md#a-change-and-what-it-started
@_spi(Host) public struct HostPresentationChange: Equatable, Sendable {
    /// Where its view stands: the keys from the root down; none for a view that very render made and took away again.
    public internal(set) var place: [ElementID]

    /// Whether the render that carries it describes that view whole - a handler of the render made the change at a view it
    /// brings: the host finds it as the view is made.
    public internal(set) var comesWithItsView = false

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

    /// By which crossing each of them comes that the host has yet to read, sent by the render itself or by a handler it ran:
    /// the run that takes them there is yet to come.
    public internal(set) var crossings: [HostSentCrossing] = []

    /// Those of them the host has yet to read.
    public var lanesToCome: UInt64 { crossings.reduce(0) { $0 | $1.lanes } }
}

/// The crossing of a state that brings lanes a presentation change sent: its number, and which lanes of the state's value.
@_spi(Host) public struct HostSentCrossing: Equatable, Sendable {
    /// The crossing's number, among its state's.
    public let number: Int

    /// The lanes it brings, the first the lowest bit.
    public let lanes: UInt64
}
