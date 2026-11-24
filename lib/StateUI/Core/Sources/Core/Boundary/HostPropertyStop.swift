// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A movement a render tells its host to stop: the property stands where the host shows it from then on, and
/// the movement is answered `.stopped` with that value. Applied before the render's patch.
/// Design: docs/design/core/acts.md#a-movement-sent-to-a-property
@_spi(Host) public struct HostPropertyStop: Equatable, Sendable {
    /// Where the view stands: the keys from the root down.
    public let place: [ElementID]

    /// The property whose movement stops.
    public let property: Prop
}
