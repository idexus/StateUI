// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension State.Storage where Value: Walked {
    /// The law the lanes `changed` travel to their destination under - every lane where none is named - and the
    /// lanes among them whose laws disagree, which land where they are sent. A lane goes by the law views
    /// declare for it, `.motionLaw(_:for:)`, and where none does by the state's own law. An engine's state takes
    /// no law.
    /// Design: docs/design/core/journeys.md#a-law-for-a-binding
    func travelling(_ changed: [Int] = []) -> (law: MotionLaw, landing: [Int]) {
        guard law.kind != .custom else {
            if declared(for: 0) != .none {
                complain("`\(origin ?? "a state")` is animated by an engine and takes no law: its "
                    + "`.motionLaw(_:for:)` changes nothing.")
            }
            return (law, [])
        }

        let lanes = changed.isEmpty ? Array(0..<max(Value.lanes, 1)) : changed
        var laws: [MotionLaw] = []
        var landing: [Int] = []
        for lane in lanes {
            switch declared(for: lane) {
            case .conflict: landing.append(lane)
            case .one(let motion): if !laws.contains(motion) { laws.append(motion) }
            case .none: if !laws.contains(law) { laws.append(law) }
            }
        }
        // The image holds one law a write: the host hears a state once a cycle.
        if laws.count > 1 {
            complain("One write of `\(origin ?? "a state")` moved numbers whose `.motionLaw(_:for:)` laws differ: they "
                + "travel together under the first. Write them apart, a frame between, for each to go its own way.")
        }
        return (laws.first ?? law, landing)
    }

    /// What the laws views declare for the number on `lane` come to: a field's source asks for its own part and
    /// its whole state, a state of several numbers for that axis.
    private func declared(for lane: Int) -> MotionLaws.Declared {
        let laws = Renderer.shared.motionLaws
        if let tie = partOf, let owner = tie.owner {
            return laws.declared(for: ObjectIdentifier(owner), part: tie.road.identity)
        }
        return laws.declared(for: ObjectIdentifier(self), part: (self as? any AxisOwner)?.axisIdentity(lane))
    }

    /// The lanes on which `target` differs from `standing`; none where either has no lanes.
    static func lanes(changedFrom standing: Value, to target: Value) -> [Int] {
        guard case .lanes(let from) = standing.carried(in: .current), case .lanes(let to) = target.carried(in: .current),
              from.count == to.count
        else { return [] }

        return from.indices.filter { from[$0] != to[$0] }
    }

    /// `value` with the lanes `lanes` taken from `other`; `value` where either has no lanes.
    static func laying(_ lanes: [Int], of other: Value, on value: Value) -> Value {
        guard case .lanes(var mine) = value.carried(in: .current), case .lanes(let theirs) = other.carried(in: .current),
              mine.count == theirs.count
        else { return value }

        for lane in lanes where mine.indices.contains(lane) { mine[lane] = theirs[lane] }
        return Value(carried: .lanes(mine)) ?? value
    }
}
