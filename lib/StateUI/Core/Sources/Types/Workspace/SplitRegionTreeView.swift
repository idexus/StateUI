// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A snapshot of the regions shown and the branches between them, in logical reading order. A branch's identity is
/// what `resetSize(_:)` and `equalize(_:)` take for the dividers between its regions.
public indirect enum SplitRegionTreeView: Equatable, Sendable {
    /// A region, whose own groups and branches `tree(in:)` reads.
    case region(SplitRegionID)

    /// A row or column of regions, its axis, and its ordered children.
    case branch(SplitNodeID, Orientation, [SplitRegionTreeView])
}
