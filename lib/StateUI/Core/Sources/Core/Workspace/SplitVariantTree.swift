// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The arrangement a layout with two keeps aside while it shows the other: its regions, trees, sizes, active
/// groups and maximized groups. The openings are the layout's, shared by both.
struct SplitVariantTree<Domain: Hashable>: Equatable {
    var regions: [SplitRegionID] = []
    var skeletonRoot = SplitNodeID(rawValue: 0)
    var skeleton: [SplitNodeID: SplitSkeletonNode] = [:]
    var roots: [SplitRegionID: SplitNodeID] = [:]
    var nodes: [SplitNodeID: SplitLayoutNode] = [:]
    var sizes: [SplitNodeID: SplitLayoutSize] = [:]
    var slack: [SplitNodeID: Double] = [:]
    var active: SplitNodeID?
    var activeGroups: [Domain: SplitNodeID] = [:]
    var scopes: Set<SplitNodeID> = []
    var maximized: [SplitMaximization] = []
}
