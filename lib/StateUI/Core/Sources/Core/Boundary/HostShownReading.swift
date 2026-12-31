// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One property of one view the application reads as the host shows it: the host tells what that view shows of
/// it, as it changes and once as the reading begins (`HostBoundary.shown(_:of:at:)`).
/// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows
@_spi(Host) public struct HostShownReading: Equatable, Sendable {
    /// Where the view stands: the keys from the root down.
    public let place: [ElementID]

    /// The property read.
    public let property: PropertyKey
}
