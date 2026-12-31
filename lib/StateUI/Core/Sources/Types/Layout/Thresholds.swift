// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A choice from numeric thresholds. Each lower bound is inclusive.
/// The order of the calls does not affect the order of the thresholds.
///
///     let count = Thresholds(1).from(480, 2).from(820, 3)
///     let columns = count.value(at: 480)
public struct Thresholds<Value: Equatable & Sendable>: Equatable, Sendable {
    private struct Step: Equatable, Sendable {
        let minimum: Double
        let value: Value
    }

    private let base: Value
    private var steps: [Step] = []

    /// Uses the base value below the first threshold and for a nonfinite input.
    public init(_ base: Value) { self.base = base }

    /// Chooses this value starting at the given number. Repeating a threshold replaces its value.
    /// A nonfinite threshold leaves the rule unchanged.
    public func from(_ minimum: Double, _ value: Value) -> Self {
        guard minimum.isFinite else {
            complain("A threshold must be finite. The threshold is ignored.")
            return self
        }
        var copy = self
        let step = Step(minimum: minimum, value: value)
        if let index = steps.firstIndex(where: { $0.minimum >= minimum }) {
            if steps[index].minimum == minimum { copy.steps[index] = step }
            else { copy.steps.insert(step, at: index) }
        } else {
            copy.steps.append(step)
        }
        return copy
    }

    /// Returns the last value whose threshold the input meets, or the base value.
    public func value(at input: Double) -> Value {
        guard input.isFinite else { return base }
        return steps.last(where: { $0.minimum <= input })?.value ?? base
    }

    /// Computes a new set of values at the same thresholds, once when the rule is made.
    public func map<Result: Equatable & Sendable>(_ transform: (Value) -> Result) -> Thresholds<Result> {
        var result = Thresholds<Result>(transform(base))
        result.steps = steps.map { .init(minimum: $0.minimum, value: transform($0.value)) }
        return result
    }

    /// The contiguous range of inputs selecting the same value as this finite input.
    @_spi(Host) public func interval(at input: Double) -> Range<Double> {
        var lower = -Double.infinity
        var current = base
        for step in steps where step.value != current {
            if step.minimum > input { return lower..<step.minimum }
            lower = step.minimum
            current = step.value
        }
        return lower..<Double.infinity
    }

    /// Whether a host needs to watch the input.
    @_spi(Host) public var varies: Bool { !steps.isEmpty }
}

extension Thresholds: HostRepresentable where Value: HostRepresentable {
    /// A constant crosses as its value. A table starts with the base and keeps the thresholds in increasing order.
    public var memberValue: MemberValue {
        guard !steps.isEmpty else { return base.memberValue }
        var parts: [MemberValue] = [.nothing, base.memberValue]
        for step in steps { parts += [.number(step.minimum), step.value.memberValue] }
        return .values(parts)
    }

    /// Reads a constant or an ordered table, rejecting a missing value or repeated threshold.
    public init?(memberValue: MemberValue) {
        guard case .values(let parts) = memberValue, parts.first == .nothing else {
            guard let value = Value(memberValue: memberValue) else { return nil }
            self.init(value)
            return
        }
        guard parts.count >= 4, parts.count.isMultiple(of: 2), let base = Value(memberValue: parts[1]) else { return nil }
        self.init(base)
        for i in stride(from: 2, to: parts.count, by: 2) {
            guard let threshold = parts[i].number, threshold.isFinite,
                  threshold > (steps.last?.minimum ?? -Double.infinity), let value = Value(memberValue: parts[i + 1]) else { return nil }
            steps.append(Step(minimum: threshold, value: value))
        }
    }
}
