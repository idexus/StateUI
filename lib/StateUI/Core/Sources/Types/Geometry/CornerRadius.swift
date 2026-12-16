// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How rounded a box's corners are: one radius for all four, or one each.
///
///     Rectangle()
///         .fill(.teal)
///         .cornerRadius(12)
public enum CornerRadius: Equatable, Sendable, HostRepresentable {
    /// The same radius on all four corners, in device units.
    case uniform(Double)

    /// A radius for each corner, in device units. Start follows the reading direction.
    case corners(topStart: Double, topEnd: Double, bottomStart: Double, bottomEnd: Double)

    /// One number or four logical radii in top-start, top-end, bottom-start, bottom-end order.
    public var memberValue: MemberValue {
        switch self {
        case .uniform(let radius):
            .number(radius)
        case .corners(let topStart, let topEnd, let bottomStart, let bottomEnd):
            .numbers([topStart, topEnd, bottomStart, bottomEnd])
        }
    }

    /// One radius back from a number, four from a run of four - nil for
    /// anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        switch memberValue {
        case .number(let radius):
            self = .uniform(radius)
        case .numbers(let radii) where radii.count == 4:
            self = .corners(topStart: radii[0], topEnd: radii[1], bottomStart: radii[2], bottomEnd: radii[3])
        default:
            return nil
        }
    }
}
