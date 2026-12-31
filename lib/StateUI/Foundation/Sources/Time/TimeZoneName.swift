// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A time zone, by its IANA name: `"Europe/Warsaw"`. A name alone, kept as it was given though the device has never heard
/// of it: what a zone's clock shows is asked of the host, `application.clock.utcOffset(of:on:)`.
///
///     let office: TimeZoneName = "Europe/Warsaw"
///
/// It is encoded as one string, the name. Foundation's rules for the zone, where the environment knows it, are
/// `TimeZone(identifier: office.identifier)`.
///
/// Design: docs/design/types/localization.md#three-choices
public struct TimeZoneName: Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    /// The IANA name.
    public let identifier: String

    /// A zone by its IANA name.
    public init(_ identifier: String) {
        self.identifier = identifier
    }

    /// A zone written as a literal: `"Europe/Warsaw"`.
    public init(stringLiteral value: String) {
        self.init(value)
    }

    /// The IANA name.
    public var description: String { identifier }
}

extension TimeZoneName: Codable {
    /// Reads the name from one string, whatever it names.
    public init(from decoder: any Decoder) throws {
        self.init(try decoder.singleValueContainer().decode(String.self))
    }

    /// Writes the name as one string.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(identifier)
    }
}
