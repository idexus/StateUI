// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How each of a view's values animates: one answer, and the exceptions to it.
/// Built by `.motionLaw(_:)` and `.motionLaw(_:_:)`; read by the differ.
/// Design: docs/design/types/motion.md#a-plan-per-view
struct MotionPlan: Equatable, Sendable {
    /// What every value animates with, where no law names it.
    var base: MotionLaw?

    /// The exceptions, in writing order; the last one naming a value wins.
    var laws: [(values: MotionValues, law: MotionLaw)] = []

    /// How one kind of value animates, or nothing where this plan says. A law for all is one for a value of no kind too.
    func motion(for values: MotionValues) -> MotionLaw? {
        for law in laws.reversed() where law.values == .all || !law.values.isDisjoint(with: values) {
            return law.law
        }

        return base
    }

    /// Compares the laws by hand: a tuple is not Equatable.
    static func == (one: MotionPlan, other: MotionPlan) -> Bool {
        one.base == other.base
            && one.laws.count == other.laws.count
            && zip(one.laws, other.laws).allSatisfy {
                $0.values == $1.values && $0.law == $1.law
            }
    }
}

extension MotionPlan {
    /// A view's own plan with the plan written on it over the top: the written
    /// base wins, and the written laws come later, so they win too.
    static func merged(_ made: MotionPlan?, under written: MotionPlan?) -> MotionPlan? {
        guard let written = written else { return made }
        guard let made = made else { return written }

        return MotionPlan(
            base: written.base ?? made.base,
            laws: made.laws + written.laws)
    }
}
