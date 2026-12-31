// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// A measured amount and its limit in the same unit. Both animate independently.
public struct Capacity: ChannelValue {
    /// The amount in use, including any excess.
    public var used: Double

    /// A positive limit, or zero when no limit is set.
    public var limit: Double

    /// Creates a reading. Supply the actual amount even when it exceeds the limit.
    public init(used: Double, limit: Double) {
        self.used = used
        self.limit = limit
    }

    /// The fraction in use, including values above one. Invalid or unbounded readings have no fraction.
    public var fraction: Double? {
        guard used.isFinite, used >= 0, limit.isFinite, limit > 0 else { return nil }
        let result = used / limit
        return result.isFinite ? result : nil
    }

    /// The amount comes first, followed by its limit.
    public var carried: CarriedForm { .lanes([used, limit]) }

    /// Reconstructs a reading from the two animated values.
    public init?(carried: CarriedForm) {
        guard case .lanes(let values) = carried, values.count == Self.lanes else { return nil }
        self.init(used: values[0], limit: values[1])
    }

    /// One lane per quantity.
    public static var lanes: Int { 2 }
}
