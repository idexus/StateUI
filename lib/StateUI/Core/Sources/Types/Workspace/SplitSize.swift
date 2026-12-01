// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The size a workspace's group, branch or region takes along its parent's axis, as an archive or a bookmark keeps it
/// and `size(_:minimum:maximum:)` declares it: its length - `fixed`, `automatic` or `proportional` with its value -
/// its bounds, and what the user made of it. A layout takes back only a size that is one.
public struct SplitSize: Codable, Hashable, Sendable {
    /// `fixed`, `automatic` or `proportional`.
    public var kind: String
    /// The points of a fixed length, the share of a proportional one.
    public var value: Double
    /// The least it takes.
    public var minimum: Double
    /// The most it takes; nil for no bound.
    public var maximum: Double?
    /// What the user made of it; nil where they left it.
    public var adjusted: Adjusted?

    /// The length the user adjusted the size to.
    public struct Adjusted: Codable, Hashable, Sendable {
        /// `fixed`, `automatic` or `proportional`.
        public var kind: String
        /// The points of a fixed length, the share of a proportional one.
        public var value: Double
    }
}
