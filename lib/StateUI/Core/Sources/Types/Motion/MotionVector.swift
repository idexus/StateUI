// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A fixed number of finite coordinates that travel together on one motion channel.
/// Keep the same meaning for each position while a series moves. A different count starts a new series.
///
///     let readings = MotionVector<3>([12, 14, 11])
public struct MotionVector<let Count: Int>: ChannelValue {
    /// The coordinates in the order supplied.
    public let values: [Double]

    /// How many coordinates the channel carries.
    public static var lanes: Int { Count }

    /// The coordinates as the host carries them.
    public var carried: CarriedForm { .lanes(values) }

    /// Accepts exactly Count finite values. An empty series has no motion channel.
    public init?(_ values: [Double]) {
        guard Count > 0, values.count == Count, values.allSatisfy(\.isFinite) else { return nil }
        self.values = values
    }

    /// Reads a sample only if it has all the coordinates of this vector and no others.
    public init?(carried: CarriedForm) {
        guard case .lanes(let values) = carried else { return nil }
        self.init(values)
    }
}
