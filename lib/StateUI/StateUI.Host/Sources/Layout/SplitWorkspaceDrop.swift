// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The destination a carried tab or group has where the hand stands: between two panels of a region over their
/// divider, before a tab over a header, at a panel's edge near it, or in the panel's middle. Whether the layout
/// accepts it is the layout's to say.
/// Design: docs/design/host/workspace.md#carrying-a-tab
@_spi(Host) public enum SplitWorkspaceDrop {
    /// The share of a panel's width or height, from each edge, in which a drop splits the panel.
    public static let edgeShare = 0.25

    /// The destination under `point`, nil where there is none.
    public static func target(at point: Point, in plan: SplitWorkspacePlacement, arrangement: SplitWorkspaceArrangement,
                              direction: LayoutDirection) -> SplitTarget? {
        // A divider between regions takes no drop; the panel edges beside it do.
        var betweenRegions = Set<SplitNodeID>()
        visit(arrangement.root, branch: { if $0.isBetweenRegions { betweenRegions.insert($0.node) } }) { _ in }
        for divider in plan.dividers.values.sorted(by: { ($0.branch.rawValue, $0.index) < ($1.branch.rawValue, $1.index) })
        where !betweenRegions.contains(divider.branch) {
            var zone = divider.slot
            if divider.allocation.orientation == .horizontal { zone.x -= 6; zone.width += 12 } else { zone.y -= 6; zone.height += 12 }
            guard zone.contains(point), let children = plan.children[divider.branch],
                  children.indices.contains(divider.index + 1) else { continue }
            return .between(split: divider.branch, first: children[divider.index], second: children[divider.index + 1])
        }
        var found: SplitTarget?
        visit(arrangement.root) { group in
            guard found == nil, let panel = plan.groups[group.node], panel.contains(point) else { return }
            if let header = group.header.flatMap({ plan.places[$0] }), header.contains(point) {
                let after = group.tabs.indices.first { index in
                    guard let tab = plan.places[group.tabs[index]] else { return false }
                    let middle = tab.x + tab.width / 2
                    return direction == .rightToLeft ? point.x > middle : point.x < middle
                }
                found = .group(group.node, before: after.map { group.tabIDs[$0] })
                return
            }
            found = edge(of: panel, at: point, direction: direction).map { .edge(of: group.node, $0) } ?? .group(group.node)
        }
        return found
    }

    private static func edge(of panel: Rect, at point: Point, direction: LayoutDirection) -> SplitEdge? {
        guard panel.width > 0, panel.height > 0 else { return nil }
        let left = (point.x - panel.x) / panel.width, top = (point.y - panel.y) / panel.height
        let nearest = [(left, direction == .rightToLeft ? SplitEdge.end : .start),
                       (1 - left, direction == .rightToLeft ? SplitEdge.start : .end),
                       (top, SplitEdge.top), (1 - top, SplitEdge.bottom)].min { $0.0 < $1.0 }
        guard let nearest, nearest.0 < edgeShare else { return nil }
        return nearest.1
    }

    private static func visit(_ node: SplitWorkspaceNode, branch: (SplitWorkspaceBranch) -> Void = { _ in },
                              _ each: (SplitWorkspaceGroup) -> Void) {
        switch node {
        case .group(let group): each(group)
        case .branch(let shown):
            branch(shown)
            shown.children.forEach { visit($0.content, branch: branch, each) }
        }
    }
}

private extension Rect {
    func contains(_ point: Point) -> Bool {
        point.x >= x && point.x < x + width && point.y >= y && point.y < y + height
    }
}
