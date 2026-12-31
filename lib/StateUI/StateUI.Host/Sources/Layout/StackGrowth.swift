// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The lengths of a stack's growing children along it: each asks its preferred length within its bounds; in more
/// room every one grows from that by one increment alike, in less each gives back in proportion to it.
/// Design: docs/design/host/layout.md#a-spacer
struct StackGrowth {
    private struct Child {
        let minimum: Double
        let preferred: Double
        let maximum: Double

        /// Its length at `step` where it grows from its preferred length by `rate` a step from `start`.
        func length(_ start: Double, _ rate: Double, _ step: Double) -> Double {
            min(max(start + rate * step, minimum), maximum)
        }
    }

    private var children: [Child] = []

    /// What the growing children ask together: each its preferred length within its bounds.
    private(set) var asked = 0.0

    /// Adds the next growing child, as its values state it along a stack of `orientation`.
    mutating func add(_ values: LayoutValues, along orientation: Orientation) {
        let vertical = orientation == .vertical
        let minimum = max(0, (vertical ? values.minimumHeight : values.minimumWidth) ?? 0)
        let maximum = (vertical ? values.maximumHeight : values.maximumWidth).map { max(minimum, $0) } ?? .infinity
        let preferred = max(0, (vertical ? values.preferredHeight : values.preferredWidth) ?? 0)
        children.append(Child(minimum: minimum, preferred: preferred, maximum: maximum))
        asked += min(max(preferred, minimum), maximum)
    }

    /// Each growing child's length, in the order added, where they have `room` among them.
    func lengths(in room: Double) -> [Double] {
        if room >= asked {
            let step = reach(room, start: { $0.preferred }, rate: { _ in 1 })
            return children.map { $0.length($0.preferred, 1, step) }
        }
        let step = reach(room, start: { _ in 0 }, rate: { $0.preferred })
        return children.map { $0.length(0, $0.preferred, step) }
    }

    /// The step at which the children's lengths - each `start + rate * step` within its bounds - add up to `room`,
    /// walked from step 0 through the steps where a child reaches a bound; the last step where none can grow more.
    private func reach(_ room: Double, start: (Child) -> Double, rate: (Child) -> Double) -> Double {
        var total = 0.0
        var changes: [(step: Double, rate: Double)] = []
        var growing = 0.0
        for child in children {
            let (from, by) = (start(child), rate(child))
            total += child.length(from, by, 0)
            guard by > 0 else { continue }
            let free = (child.minimum - from) / by
            let bound = (child.maximum - from) / by
            guard bound > max(0, free) else { continue }
            if free > 0 { changes.append((free, by)) } else { growing += by }
            if bound.isFinite { changes.append((bound, -by)) }
        }
        var left = room - total
        var step = 0.0
        for change in changes.sorted(by: { $0.step < $1.step }) {
            let increase = (change.step - step) * growing
            if growing > 0, left <= increase { return step + left / growing }
            left -= increase
            step = change.step
            growing += change.rate
        }
        return growing > 0 ? step + max(0, left) / growing : step
    }
}
