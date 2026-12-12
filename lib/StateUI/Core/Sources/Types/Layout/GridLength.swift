// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How much room one grid row or column takes.
///
///     Grid { … }
///         .rows(.automatic, .fill, .proportional(2), .fixed(100))
///
/// Three kinds: `.automatic` fits the content, `.proportional` shares what is left
/// in proportion, and `.fixed` is device units. The proportional rows are
/// settled last, out of whatever the automatic and fixed rows leave.
public enum GridLength: Equatable, Sendable, HostRepresentable {
    /// As much as the content needs, and no more.
    case automatic

    /// A share of what is left over, in proportion to the other shares: two
    /// columns of `.fill` and `.proportional(2)` split it one to two.
    case proportional(Double)

    /// Exactly this many device units, whatever the content measures at.
    case fixed(Double)

    /// One share of what is left - the same as `.proportional(1)`.
    public static var fill: GridLength { .proportional(1) }

    /// Which of the three kinds a length is, as the number that crosses.
    /// Design: docs/design/types/vocabularies.md#a-kind-first
    enum Kind: Int32, Sendable {
        case fixed = 0
        case proportional = 1
        case automatic = 2
    }

    /// The kind, then its number; `.automatic` carries 1, so every length has both
    /// parts.
    public var memberValue: MemberValue {
        switch self {
        case .automatic:
            return .values([.enumeration(Kind.automatic.rawValue), .number(1)])
        case .proportional(let share):
            return .values([.enumeration(Kind.proportional.rawValue), .number(share)])
        case .fixed(let length):
            return .values([.enumeration(Kind.fixed.rawValue), .number(length)])
        }
    }

    /// The length a kind and its number name - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .values(let parts) = memberValue, parts.count == 2,
              case .enumeration(let number) = parts[0], let kind = Kind(rawValue: number),
              case .number(let amount) = parts[1]
        else { return nil }

        switch kind {
        case .automatic: self = .automatic
        case .proportional: self = .proportional(amount)
        case .fixed: self = .fixed(amount)
        }
    }
}

extension GridLength {
    var archived: (kind: String, value: Double) {
        switch self {
        case .automatic: ("automatic", 0)
        case .proportional(let share): ("proportional", share)
        case .fixed(let points): ("fixed", points)
        }
    }

    /// The archived length, independent of the layout that uses it.
    init?(archived kind: String, _ value: Double) {
        guard value.isFinite, value >= 0 else { return nil }
        switch kind {
        case "automatic": self = .automatic
        case "proportional": self = .proportional(value)
        case "fixed": self = .fixed(value)
        default: return nil
        }
    }
}

extension GridLength {
    /// Whether a divider can record this length for a child declared as `declared`.
    func adjusts(_ declared: GridLength) -> Bool {
        switch (declared, self) {
        case (.automatic, .fixed(let amount)): amount.isFinite && amount >= 0
        case (.proportional(let weight), .proportional(let amount)): weight.isFinite && weight > 0 && amount.isFinite && amount >= 0
        case (.automatic, .proportional(let weight)): weight.isFinite && weight >= 0
        default: false
        }
    }
}
