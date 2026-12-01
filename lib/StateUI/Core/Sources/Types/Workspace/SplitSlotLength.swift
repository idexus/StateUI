// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A workspace slot's length as an archive or a bookmark keeps it: `fixed`, `automatic` or `proportional` with its
/// value, its bounds, and what the user made of it. A layout takes back only a length that is one.
public struct SplitSlotLength: Codable, Hashable, Sendable {
    /// `fixed`, `automatic` or `proportional`.
    public var kind: String
    /// The points of a fixed length, the share of a proportional one.
    public var value: Double
    /// The least the slot takes.
    public var minimum: Double
    /// The most it takes; nil for no bound.
    public var maximum: Double?
    /// What the user made of it; nil where they left it.
    public var adjusted: Adjusted?

    /// The length the user adjusted a slot to.
    public struct Adjusted: Codable, Hashable, Sendable {
        /// `fixed`, `automatic` or `proportional`.
        public var kind: String
        /// The points of a fixed length, the share of a proportional one.
        public var value: Double
    }
}
