// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The device's clock, asked of its host at once: how far its zone is from UTC at a moment, and what its time field
/// lets the user set.
/// Design: docs/design/types/dates-and-time.md#one-moment-in-two-pickers
@_spi(Host) public struct HostLocalClock {
    /// How many seconds east of UTC the device's zone stands at a whole second since 1970, by the platform's own rules;
    /// nil where it has none for that moment.
    public var utcOffset: @MainActor (_ second: Int64) -> Int?

    /// Whether the host's time field sets seconds: what it reports of them is the user's, zero included.
    public var setsSeconds: Bool

    /// A clock answering by `utcOffset`, its time field setting seconds or not.
    public init(setsSeconds: Bool = false, utcOffset: @escaping @MainActor (_ second: Int64) -> Int?) {
        self.setsSeconds = setsSeconds
        self.utcOffset = utcOffset
    }
}
