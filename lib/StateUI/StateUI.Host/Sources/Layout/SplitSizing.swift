// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The allocation and user adjustments of one split, keyed by child identity on each axis.
@_spi(Host) public struct SplitSizing {
    private var horizontal = Axis()
    private var vertical = Axis()
    private var inputs: [SplitSlot] = []
    private var axisOfInputs: Orientation?
    private var latest: SplitAllocation?
    private var generation = 0

    /// A split initially uses its children's declared lengths.
    public init() {}

    /// Accepts the complete adjustment record from the renderer.
    public mutating func apply(_ adjustments: [SplitAdjustment]) {
        let changedHorizontal = horizontal.apply(adjustments.first { $0.orientation == .horizontal })
        let changedVertical = vertical.apply(adjustments.first { $0.orientation == .vertical })
        if changedHorizontal || changedVertical {
            latest = nil
            axisOfInputs = nil
        }
    }

    /// The children the sizing last divided, in their order.
    public var children: [ElementID] { inputs.map(\.id) }

    /// The adjustment record to commit for an axis after the user moves a divider.
    public func adjustment(for orientation: Orientation) -> SplitAdjustment {
        let axis = orientation == .horizontal ? horizontal : vertical
        return SplitAdjustment(orientation: orientation, sizes: axis.order.compactMap { axis.overrides[$0] }, slackWeight: axis.slack)
    }

    /// Forgets removed children on both axes and superseded declarations on the current axis.
    public mutating func reconcile(_ slots: [SplitSlot], orientation: Orientation) {
        if axisOfInputs == orientation && inputs == slots { return }
        axisOfInputs = orientation
        inputs = slots
        latest = nil
        let ids = Set(slots.map(\.id))
        if orientation == .horizontal {
            horizontal.reconcile(slots)
            vertical.keep(ids)
        } else {
            vertical.reconcile(slots)
            horizontal.keep(ids)
        }
    }

    /// Divides a finite length, or measures each slot at its natural size when the length is unbounded.
    public mutating func allocation(_ slots: [SplitSlot], orientation: Orientation, available: Double?, divider: Double) -> SplitAllocation {
        reconcile(slots, orientation: orientation)
        let axis = orientation == .horizontal ? horizontal : vertical
        let visible = slots.filter(\.isVisible).map { axis.applying(to: $0) }
        let gap = max(0, GeometryArithmetic.distance(divider))
        let room = available.flatMap { $0.isFinite ? max(0, $0) : nil }
        let budget = room.map { max(0, $0 - Double(max(0, visible.count - 1)) * gap) }
        let lengths = budget.map { Self.lengths(of: visible, in: $0, slack: axis.slack) } ?? visible.map(\.preferred)
        var plan = SplitAllocation(orientation: orientation, slots: visible, lengths: lengths, divider: gap, available: room)
        plan.generation = generation
        if latest != plan {
            generation &+= 1
            plan.generation = generation
            latest = plan
        }
        return plan
    }

    /// Applies a logical delta to the frozen allocation. An unchanged, invalid or stale gesture writes nothing.
    @discardableResult
    public mutating func resize(_ allocation: SplitAllocation, at index: Int, by delta: Double) -> Bool {
        guard allocation == latest, delta.isFinite, let range = allocation.deltaRange(at: index) else { return false }
        let step = min(range.upperBound, max(range.lowerBound, delta))
        guard step != 0 else { return false }
        var target = allocation.lengths
        target[index] += step
        target[index + 1] -= step
        if allocation.orientation == .horizontal {
            horizontal.update(allocation, target: target, divider: index)
        } else {
            vertical.update(allocation, target: target, divider: index)
        }
        latest = nil
        return true
    }

    private static func lengths(of slots: [SplitSlot], in budget: Double, slack: Double) -> [Double] {
        var result = slots.map(\.lower)
        let minimum = result.reduce(0, +)
        guard budget > minimum else { return result }
        let roomForIdeals = budget - minimum
        let automatic = slots.lazy.filter { $0.length == .automatic }
        let largest = automatic.map { $0.preferred - $0.lower }.max() ?? 0
        let units = largest == 0 ? 0 : automatic.reduce(0.0) { $0 + ($1.preferred - $1.lower) / largest }
        let compress = largest > 0 && roomForIdeals / largest < units
        var proportional: [Int] = [], shares: [SplitShare] = []
        var reserved = 0.0
        for (i, slot) in slots.enumerated() {
            switch slot.length {
            case .automatic:
                let wanted = slot.preferred - slot.lower
                result[i] += compress ? roomForIdeals * ((wanted / largest) / units) : wanted
                reserved += result[i]
            case .fixed:
                reserved += result[i]
            case .proportional(let weight):
                proportional.append(i)
                shares.append(SplitShare(weight: max(0, GeometryArithmetic.distance(weight)), minimum: slot.lower, maximum: slot.upper))
            }
        }
        if slack > 0 { shares.append(SplitShare(weight: slack, minimum: 0, maximum: .infinity)) }
        let lengths = SplitShare.lengths(shares, in: budget - reserved)
        for (i, value) in zip(proportional, lengths) { result[i] = value }
        return result
    }

    private struct Axis {
        var declarations: [ElementID: GridLength] = [:]
        var overrides: [ElementID: SplitElementAdjustment] = [:]
        var order: [ElementID] = []
        var slack = 0.0
        // The renderer matches a committed share to the panels in its patch. A local drag still belongs to its old slots.
        var slackIsCommitted = false

        mutating func apply(_ record: SplitAdjustment?) -> Bool {
            let updates = Dictionary((record?.sizes ?? []).map { ($0.element, $0) }, uniquingKeysWith: { _, last in last })
            let end = record?.slackWeight ?? 0
            slackIsCommitted = true
            if overrides == updates && slack == end { return false }
            overrides = updates
            order = record?.sizes.map(\.element) ?? []
            slack = end
            return true
        }

        mutating func keep(_ ids: Set<ElementID>) {
            if !slackIsCommitted && declarations.keys.contains(where: { !ids.contains($0) }) { slack = 0 }
            declarations = declarations.filter { ids.contains($0.key) }
            overrides = overrides.filter { ids.contains($0.key) }
            order.removeAll { !ids.contains($0) }
        }

        mutating func reconcile(_ slots: [SplitSlot]) {
            let next = Dictionary(uniqueKeysWithValues: slots.map { ($0.id, $0.length) })
            if !slackIsCommitted && next != declarations { slack = 0 }
            declarations = next
            overrides = overrides.filter { next[$0.key] == $0.value.declared }
            order = slots.map(\.id)
        }

        func applying(to slot: SplitSlot) -> SplitSlot {
            guard let override = overrides[slot.id] else { return slot }
            var updated = slot
            switch (slot.length, override.value) {
            case (.automatic, .fixed(let preferred)): updated.ideal = preferred
            case (.proportional, .proportional), (.automatic, .proportional): updated.length = override.value
            default: break
            }
            return updated
        }

        mutating func update(_ allocation: SplitAllocation, target: [Double], divider: Int) {
            let weights = SplitWeights(allocation: allocation, target: target, declarations: declarations)
            for (i, slot) in allocation.slots.enumerated() {
                guard let declared = declarations[slot.id] else { continue }
                let value: GridLength
                switch slot.length {
                case .automatic where i == divider || i == divider + 1 || allocation.lengths[i] < slot.preferred:
                    value = .fixed(target[i])
                case .proportional:
                    value = .proportional(weights.weight(for: target[i]))
                default: continue
                }
                overrides[slot.id] = SplitElementAdjustment(element: slot.id, declared: declared, value: value)
            }
            slack = weights.weight(for: allocation.slack)
            slackIsCommitted = false
        }
    }
}
