// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The stable identity of a region within one workspace layout.
public struct SplitRegionID: Hashable, Codable, Sendable {
    /// The number assigned by this layout.
    public let rawValue: UInt64
}
