// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension SplitPresentation {
    struct Drag {
        let handle: UInt64
        let original: SplitAllocation
        let start: SplitSizing
        let index: Int
        let grabbedOffset: Double
        var delta = 0.0
    }

    func hear(_ input: HeardInput, on divider: MountedElement, in runtime: HostRuntime) -> Bool {
        switch input {
        case .drag(let phase, let x, let y, _):
            let movement = orientation == .horizontal ? x : y
            switch phase {
            case .began:
                guard let info = dividers[divider.id], info.isAdjustable, let allocation = placement?.allocation else { return false }
                let travel = runtime.travelingLayouts.travel(of: divider.mount)
                let offset = travel.map {
                    let a = $0.standing, b = $0.destination
                    let physical = orientation == .horizontal
                        ? a.x - b.x + (a.width - b.width) / 2 : a.y - b.y + (a.height - b.height) / 2
                    return allocation.logicalDelta(physical, direction: direction)
                } ?? 0
                drag = Drag(handle: divider.mount, original: allocation, start: sizing, index: info.index,
                            grabbedOffset: offset, delta: offset + allocation.logicalDelta(movement, direction: direction))
                runtime.toolkit?.focus(divider)
                invalidate?()
                publishContexts()
            case .changed:
                guard let held = drag, held.handle == divider.mount else { return false }
                drag?.delta = held.grabbedOffset + held.original.logicalDelta(movement, direction: direction)
                invalidate?()
            case .ended:
                guard let held = drag, held.handle == divider.mount else { return false }
                drag = nil
                var adjusted = held.start
                let final = held.grabbedOffset + held.original.logicalDelta(movement, direction: direction)
                if adjusted.resize(held.original, at: held.index, by: final) {
                    commit(adjusted, in: runtime)
                }
                invalidate?()
                publishContexts()
            case .cancelled:
                guard drag?.handle == divider.mount else { return false }
                drag = nil
                invalidate?()
                publishContexts()
            }
            return true
        case .accessibilityAdjustment(let change):
            guard dividers[divider.id]?.isAdjustable == true else { return false }
            step(divider, by: change == .increment ? 8 : -8, in: runtime)
            return true
        default:
            return false
        }
    }

    func press(_ key: Key, on divider: MountedElement, in runtime: HostRuntime) -> Bool {
        if key == .escape { return hear(.drag(.cancelled, x: 0, y: 0, from: .zero), on: divider, in: runtime) }
        guard let info = dividers[divider.id], info.isAdjustable, let plan = placement?.allocation else { return false }
        let delta: Double
        switch key {
        case .leftArrow where orientation == .horizontal, .upArrow where orientation == .vertical:
            delta = plan.logicalDelta(-8, direction: direction)
        case .rightArrow where orientation == .horizontal, .downArrow where orientation == .vertical:
            delta = plan.logicalDelta(8, direction: direction)
        case .home: delta = info.minimum - info.value
        case .end: delta = info.maximum - info.value
        default: return false
        }
        step(divider, by: delta, in: runtime)
        return true
    }

    func step(_ divider: MountedElement, by delta: Double, in runtime: HostRuntime) {
        guard let info = dividers[divider.id], let plan = placement?.allocation, drag == nil else { return }
        var adjusted = sizing
        guard adjusted.resize(plan, at: info.index, by: delta) else { return }
        commit(adjusted, in: runtime)
        invalidate?()
    }

    private func commit(_ adjusted: SplitSizing, in runtime: HostRuntime) {
        sizing = adjusted
        let record = adjusted.adjustment(for: orientation)
        owner?.send(SplitViewContract.resized.token, [record.memberValue], in: runtime)
    }
}
