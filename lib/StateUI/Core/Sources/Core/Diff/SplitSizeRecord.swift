// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The accepted adjustments of one live split, keyed by the renderer's panel IDs.
@MainActor
final class SplitSizeRecord {
    @State private var revision = 0
    private(set) var adjustments: [SplitAdjustment] = []
    private var orientation: Orientation = .horizontal
    private var panels: [ElementID: GridLength] = [:]
    private var order: [ElementID] = []

    func listen(on node: inout Node) {
        node.readsWhenDescribed { [self] node in
            _ = revision
            node.describe(SplitViewContract.adjustments, adjustments.isEmpty ? nil : adjustments)
        }
        // A change made against panels standing otherwise now - another order, another panel - records nothing.
        node.addHandler(SplitViewContract.resized) { [self] made in
            let change = made.adjustment
            guard made.panels == order, change.orientation == orientation,
                  change.sizes.allSatisfy({ panels[$0.element] == $0.declared }) else { return }
            let next = adjustments.filter { $0.orientation != change.orientation } + [change]
            let ordered = next.sorted { $0.orientation.rawValue < $1.orientation.rawValue }
            if ordered != adjustments { adjustments = ordered; revision += 1 }
        }
    }

    func reconcile(_ children: [RenderedNode], orientation: Orientation) {
        let next = Dictionary(uniqueKeysWithValues: children.map {
            ($0.id, $0.properties[ViewContract.splitLength.token].flatMap(GridLength.init(memberValue:)) ?? .fill)
        })
        let previous = panels
        let previousAxis = self.orientation
        panels = next
        order = children.map(\.id)
        self.orientation = orientation
        guard previous != next || previousAxis != orientation else { return }
        let changedPanels = previous.keys != next.keys
        adjustments = adjustments.compactMap { adjustment in
            let sizes = adjustment.sizes.filter { size in
                guard let declared = next[size.element] else { return false }
                return adjustment.orientation != orientation || declared == size.declared
            }
            let declarationsChanged = adjustment.orientation == orientation && previousAxis == orientation && previous != next
            let slack = changedPanels || declarationsChanged || sizes.count != adjustment.sizes.count ? 0 : adjustment.slackWeight
            return sizes.isEmpty && slack == 0 ? nil : SplitAdjustment(orientation: adjustment.orientation, sizes: sizes, slackWeight: slack)
        }
    }

    /// May clear an adjustment when a panel alone rebuilt with a different declared length.
    func describe(in properties: inout [PropertyKey: MemberValue], previously old: MemberValue?, into patch: inout HostPatch) {
        let member = SplitViewContract.adjustments.token
        let value = adjustments.isEmpty ? nil : adjustments.memberValue
        guard properties[member] != value else { return }
        properties[member] = value
        patch.properties[member] = value == old && !patch.fresh ? nil : value
        if old != nil && value == nil && !patch.clearedProperties.contains(member) {
            patch.clearedProperties.append(member)
            patch.clearedProperties.sort()
        }
    }
}
