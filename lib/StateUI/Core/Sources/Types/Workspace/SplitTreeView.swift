// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A snapshot of the groups and branches in a region, in logical reading order.
public indirect enum SplitTreeView: Equatable, Sendable {
    /// A group whose tabs can be read from the layout using this identity.
    case group(SplitNodeID)

    /// A branch, its axis, and its ordered children.
    case branch(SplitNodeID, Orientation, [SplitTreeView])
}
