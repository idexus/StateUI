// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The sizes one live split shows and the user gives: a layout, the one the split is lent or its own, read for the
/// panels standing now - a panel by its key - and written only by a resize the user completes.
/// Design: docs/design/host/layout.md#a-split-views-layout-kept
@MainActor
final class SplitSizeRecord {
    /// The split's own layout, while none is lent.
    @State private var own = SplitViewLayout()
    /// The layout the split is lent; nil for its own.
    private var lent: Binding<SplitViewLayout>?
    private var orientation: Orientation = .horizontal
    /// The panels as they stand: each one's element, key and declared length, in order.
    private var panels: [(id: ElementID, key: SplitPanelKey, declared: GridLength)] = []

    /// The layout shown, read: the split is its reader.
    private var layout: SplitViewLayout { lent?.wrappedValue ?? own }

    /// What the layout gives the panels standing now: each axis's sizes of panels standing under their key - along
    /// the split's axis, at the length they declared then - and its share left at the end only while every panel it
    /// sized stands so. A size that fits no panel now stays in the layout, unread.
    var adjustments: [SplitAdjustment] {
        let standing = Dictionary(panels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        return layout.axes.compactMap { axis in
            let sizes = axis.panels.compactMap { size -> SplitElementAdjustment? in
                guard let panel = standing[size.key], axis.orientation != orientation || panel.declared == size.adjustment.declared
                else { return nil }
                return SplitElementAdjustment(element: panel.id, declared: size.adjustment.declared, value: size.adjustment.value)
            }
            let slack: Double
            if let required = axis.slackPanels {
                slack = required.isEmpty || (sizes.count == axis.panels.count && Set(required) == Set(standing.keys)) ? axis.slack : 0
            } else {
                slack = sizes.count == axis.panels.count && sizes.count == panels.count ? axis.slack : 0
            }
            return sizes.isEmpty && slack == 0 ? nil : SplitAdjustment(orientation: axis.orientation, sizes: sizes, slackWeight: slack)
        }
    }

    func listen(on node: inout Node) {
        lent = node.split?.layout
        node.readsWhenDescribed(writing: nil) { [self] node in
            let shown = adjustments
            node.describe(SplitViewContract.adjustments, shown.isEmpty ? nil : shown)
        }
        // A change made against panels standing otherwise now - another order, another panel - records nothing.
        node.addHandler(SplitViewContract.resized) { [self] made in
            let change = made.adjustment
            guard made.panels == panels.map(\.id), change.orientation == orientation,
                  change.sizes.allSatisfy({ size in panels.contains { $0.id == size.element && $0.declared == size.declared } })
            else { return }
            write(change)
        }
    }

    /// Writes the axis `change` sized, the user's: the other axis keeps the sizes of panels still standing.
    private func write(_ change: SplitAdjustment) {
        let keys = Dictionary(panels.map { ($0.id, $0.key) }, uniquingKeysWith: { first, _ in first })
        let standing = Set(panels.map(\.key))
        var next = layout
        next.axes = next.axes.compactMap { axis in
            guard axis.orientation != change.orientation else { return nil }
            let kept = axis.panels.filter { standing.contains($0.key) }
            let keepsSlack = kept.count == axis.panels.count
            let slack = keepsSlack ? axis.slack : 0
            return kept.isEmpty && slack == 0 ? nil : SplitViewAxisSizes(
                orientation: axis.orientation, panels: kept, slack: slack, slackPanels: keepsSlack ? axis.slackPanels : nil)
        }
        let sizes = change.sizes.compactMap { size -> SplitViewPanelSize? in
            guard let key = keys[size.element], let adjustment = SplitPanelAdjustment(declared: size.declared, value: size.value)
            else { return nil }
            return SplitViewPanelSize(key: key, adjustment: adjustment)
        }
        let required = change.slackWeight > 0 && sizes.count != panels.count ? panels.map(\.key) : nil
        next.axes.append(SplitViewAxisSizes(orientation: change.orientation, panels: sizes,
                                           slack: change.slackWeight, slackPanels: required))
        next.axes.sort { $0.orientation.rawValue < $1.orientation.rawValue }
        guard next != layout else { return }
        if let lent {
            guard lent.reaches() else { return }
            _ = lent.put(next, origin: .user)
        } else {
            own = next
        }
    }

    /// Takes the panels as they stand - their order, keys and declared lengths - and the split's axis; nothing the
    /// layout holds is dropped here, so a render writes no state.
    func reconcile(_ children: [RenderedNode], orientation: Orientation) {
        self.orientation = orientation
        let keys = children.enumerated().map { SplitPanelKey($1.identity?.written.value, position: $0) }
        var named: [SplitPanelKey: Int] = [:]
        for key in keys { named[key, default: 0] += 1 }
        panels = children.enumerated().map { index, child in
            // Two ids may be written alike - a case and its raw value: the sizes of those go by their places.
            let shared = named[keys[index], default: 0] > 1
            if shared {
                complain("two panels of a split keep their sizes under one name, \(keys[index]): they are told apart by where they "
                    + "stand; give each an id of its own words or number (`id:`).", code: .repeatedIdentity)
            }
            // A panel on an anchor, or on one in another, is known by the name of the view held, which says its length too.
            var view = child
            while view.type == .anchor, let held = view.children.first { view = held }
            return (child.id, shared ? .position(index) : keys[index],
                    view.properties[ViewContract.splitLength.token].flatMap(GridLength.init(memberValue:)) ?? .fill)
        }
    }

    /// May clear an adjustment when a panel alone rebuilt with a different declared length.
    func describe(in properties: inout [PropertyKey: MemberValue], previously old: MemberValue?, into patch: inout HostPatch) {
        let member = SplitViewContract.adjustments.token
        let value = adjustments.isEmpty ? nil : adjustments.memberValue
        guard properties[member] != value else { return }
        properties[member] = value
        // Read before the panels were known, it may have been named as gone.
        if value != nil { patch.clearedProperties.removeAll { $0 == member } }
        patch.properties[member] = value == old && !patch.fresh ? nil : value
        if old != nil && value == nil && !patch.clearedProperties.contains(member) {
            patch.clearedProperties.append(member)
            patch.clearedProperties.sort()
        }
    }
}
