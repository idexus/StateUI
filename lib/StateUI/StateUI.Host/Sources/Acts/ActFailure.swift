// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Why an act could not be performed, which fails it.
@_spi(Host) public struct ActFailure: Error, Equatable, CustomStringConvertible {
    /// The reason the caller hears.
    public let reason: String

    /// A failure for `reason`.
    public init(_ reason: String) {
        self.reason = reason
    }

    /// The reason.
    public var description: String { reason }
}
