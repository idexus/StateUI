// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension State.Storage where Value: ChannelValue {
    /// The law the lanes `changed` travel to their destination under - every lane where none is named - and the
    /// lanes among them whose laws disagree, which land where they are sent. A lane goes by the law views
    /// declare for it, `.motionLaw(_:for:)`, and where none does by the application's. A state an engine
    /// animates takes no law: what the host is handed is the engine's.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    func travelling(_ changed: [Int] = []) -> (law: MotionLaw, landing: [Int]) {
        guard !engineAnimates else { return (.custom, []) }

        let lanes = changed.isEmpty ? Array(0..<max(Value.lanes, 1)) : changed
        var laws: [MotionLaw] = []
        var landing: [Int] = []
        for lane in lanes {
            guard let law = law(on: lane) else {
                landing.append(lane)
                continue
            }
            if !laws.contains(law) { laws.append(law) }
        }
        // The image holds one law a write: the host hears a state once a cycle.
        if laws.count > 1 {
            complain("One write of `\(authorName ?? "a state")` moved numbers whose `.motionLaw(_:for:)` laws differ: they "
                + "travel together under the first. Write them apart, a frame between, for each to go its own way.")
        }
        return (laws.first ?? .inherited, landing)
    }

    /// The law `lanes` travel under as they cross now - `laid`, the law the write was laid under, while any of them
    /// still goes by it, else the first any goes by; said nothing of, a write having said what its lanes disagree
    /// on. An engine's state takes the engine's.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    func settled(_ lanes: [Int], keeping laid: MotionLaw? = nil) -> MotionLaw {
        guard !engineAnimates else { return .custom }
        let laws = lanes.compactMap { self.law(on: $0) }
        if let laid, laws.contains(laid) { return laid }
        return laws.first ?? .inherited
    }

    /// The law the number on `lane` comes to rest under where nothing names one - a hand let go still, a wheel's
    /// notch: what views declare for it, `.none` where they disagree, else the application's; nil where an engine
    /// animates the state.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    func restingLaw(lane: Int) -> MotionLaw? {
        guard !engineAnimates else { return nil }

        return (law(on: lane) ?? .none).resolved(against: image?.inherited ?? .inherited)
    }

    /// The law the number on `lane` goes by; nil where the laws declared for it disagree.
    private func law(on lane: Int) -> MotionLaw? {
        switch declared(for: lane) {
        case .conflict: nil
        case .one(let motion): motion
        // A part of a state an engine animates is a source of its own, under its own law.
        case .none, .animator: .inherited
        }
    }

    /// What the laws views declare for the number on `lane` come to: a field's source asks for its own part and
    /// its whole state, a state of several numbers for that axis.
    private func declared(for lane: Int) -> MotionDeclarations.Settled {
        let laws = Renderer.shared.motionDeclarations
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
