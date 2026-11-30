// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A destination for opening or moving content in a workspace.
public enum SplitTarget: Equatable, Sendable {
    /// Inserts tabs before an existing tab in the group, or appends them when the position is omitted.
    case group(_ group: SplitNodeID, before: SplitTabID? = nil)

    /// Places a neighbor at the given edge of a group or branch.
    case edge(of: SplitNodeID, _ edge: SplitEdge)

    /// Places a neighbor against an outer edge of the entire region.
    case regionEdge(_ region: SplitRegionID, _ edge: SplitEdge)

    /// Inserts between two direct children that must still be adjacent in this order.
    case between(split: SplitNodeID, first: SplitNodeID, second: SplitNodeID)
}
