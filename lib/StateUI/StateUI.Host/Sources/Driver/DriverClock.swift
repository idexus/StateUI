// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A clock a test winds by hand, in milliseconds: a host's display frames run at the time it says.
@_spi(Host) @MainActor
public final class DriverClock {
    /// The time now, in milliseconds.
    public var now = 0.0

    /// A clock at 0.
    public init() {}
}
