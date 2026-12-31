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
        var axis: Orientation { original.orientation }
    }



    func hear(_ input: HeardInput, on divider: MountedElement, in runtime: HostRuntime) -> Bool {
        switch input {
        case .drag(let phase, let x, let y, _):
            func movement(_ axis: Orientation) -> Double { axis == .horizontal ? x : y }
            switch phase {
            case .began:
                guard let info = dividers[divider.id], info.isAdjustable, let allocation = placement?.allocation else { return false }
                let axis = allocation.orientation
                let travel = runtime.travelingLayouts.travel(of: divider.mount)
                let offset = travel.map {
                    let a = $0.standing, b = $0.destination
                    let physical = axis == .horizontal
                        ? a.x - b.x + (a.width - b.width) / 2 : a.y - b.y + (a.height - b.height) / 2
                    return allocation.logicalDelta(physical, direction: direction)
                } ?? 0
                drag = Drag(handle: divider.mount, original: allocation, start: sizing, index: info.index,
                            grabbedOffset: offset, delta: offset + allocation.logicalDelta(movement(axis), direction: direction))
                invalidate?()
                publishContexts()
            case .changed:
                guard let held = drag, held.handle == divider.mount else { return false }
                drag?.delta = held.grabbedOffset + held.original.logicalDelta(movement(held.axis), direction: direction)
                invalidate?()
            case .ended:
                guard let held = drag, held.handle == divider.mount else { return false }
                drag = nil
                var adjusted = held.start
                let final = held.grabbedOffset + held.original.logicalDelta(movement(held.axis), direction: direction)
                if adjusted.resize(held.original, at: held.index, by: final) {
                    commit(adjusted, axis: held.axis, in: runtime)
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
        case .leftArrow where info.axis == .horizontal, .upArrow where info.axis == .vertical:
            delta = plan.logicalDelta(-8, direction: direction)
        case .rightArrow where info.axis == .horizontal, .downArrow where info.axis == .vertical:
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
        commit(adjusted, axis: plan.orientation, in: runtime)
        invalidate?()
    }

    /// Shows `adjusted` while the commit is on its way, then takes the sizing the core answers with: the commit's
    /// own where it took it, the one standing before where it refused it.
    /// Design: docs/design/host/layout.md#resizable-splits
    private func commit(_ adjusted: SplitSizing, axis: Orientation, in runtime: HostRuntime) {
        let record = adjusted.adjustment(for: axis)
        sizing = adjusted
        let made = SplitViewAdjustment(panels: adjusted.children, adjustment: record)
        tell(SplitViewContract.resized.token, made.memberValue, in: runtime)
    }

    /// Tells the owner a commit and waits for its answer: once its handler has run, a commit that left no render owed
    /// was refused and the committed state is taken again at once; one with a render owed is taken from the patch
    /// that render applies.
    private func tell(_ event: EventKey, _ value: MemberValue, in runtime: HostRuntime) {
        guard let owner, owner.lifecycle == .active, let handler = owner.handler(event) else { return }
        runtime.dispatch(handler, payload: [value]) { [weak self, weak runtime] in
            guard let self, let runtime else { return }
            if runtime.core.needsRender {
                self.answering = (runtime.intake.baseline, runtime.intake)
            } else {
                self.retakes = true
                self.invalidate?()
            }
        }
    }
}
