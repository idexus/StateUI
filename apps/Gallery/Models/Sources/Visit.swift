// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

public import StateUIFoundation

/// A visit in the surgery's own clock: a day and a time with no zone, and the zone's name beside them.
public struct Visit: Codable, Equatable, Sendable {
    public var startsAt: LocalDateTime
    public var timeZone: TimeZoneName

    public init(startsAt: LocalDateTime, timeZone: TimeZoneName) {
        self.startsAt = startsAt
        self.timeZone = timeZone
    }
}
