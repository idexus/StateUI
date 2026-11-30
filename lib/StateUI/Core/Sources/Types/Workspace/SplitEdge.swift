// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A logical edge at which a workspace can place a neighboring group or branch.
public enum SplitEdge: Equatable, Sendable {
    /// The first side in reading order.
    case start

    /// The last side in reading order.
    case end

    /// The upper side.
    case top

    /// The lower side.
    case bottom
}
