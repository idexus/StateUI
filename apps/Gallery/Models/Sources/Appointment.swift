// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `Date`'s own module, without the calendars and languages a Web module would carry with it.
#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

/// A meeting: one moment for everybody who joins it.
public struct Appointment: Codable, Equatable, Sendable {
    public var startsAt: Date

    public init(startsAt: Date) {
        self.startsAt = startsAt
    }
}
