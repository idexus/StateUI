// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where one arrangement of a workspace surface puts its places and dividers.
@_spi(Host) public struct SplitWorkspacePlacement {
    /// Each frame, header and content place, in the surface's coordinates.
    public internal(set) var places: [ElementID: Rect] = [:]
    /// Each divider's visible slot and the boundary it adjusts.
    public internal(set) var dividers: [ElementID: SplitWorkspaceDivider] = [:]
    /// Each group's panel.
    public internal(set) var groups: [SplitNodeID: Rect] = [:]
    /// Each branch's allocation before any preview, the base a divider gesture starts from.
    public internal(set) var allocations: [SplitNodeID: SplitAllocation] = [:]
    /// Each branch's children in logical order.
    public internal(set) var children: [SplitNodeID: [SplitNodeID]] = [:]
    /// The full size of the arrangement, including room past the bounds where minimums do not fit.
    public internal(set) var extent = Size.zero
    /// Whether the room shows the active group alone, its picker before its tabs.
    public internal(set) var isNarrow = false
    /// What each content reaching under its panel's header keeps clear: the header and the room under it.
    public internal(set) var clearances: [ElementID: Clearance] = [:]
}

/// A divider between two children of one workspace branch.
@_spi(Host) public struct SplitWorkspaceDivider: Equatable {
    /// The branch the divider adjusts.
    public let branch: SplitNodeID
    /// The index of the child before the divider.
    public let index: Int
    /// The divider's visible slot.
    public let slot: Rect
    /// The branch's allocation as shown, including a preview.
    public let allocation: SplitAllocation
}
