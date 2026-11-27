// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The part of a `ZStack`'s room a child stands in: a rectangle in device
/// units or in fractions of the room.
///
///     Text("Badge").area(.absolute(Rect(x: 16, y: 16, width: 120, height: 40)))
///     Rectangle()
///         .fill(.red)
///         .area(.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)))
///
/// A child that names no area stands in the whole room.
public enum Area: Equatable, Sendable, HostRepresentable {
    /// A rectangle in device units from the room's top left.
    case absolute(Rect)

    /// A rectangle in fractions of the room: `.proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1))` is its right half.
    case proportional(Rect)

    /// Which of the two kinds an area is, as the number that crosses.
    /// Design: docs/design/types/vocabularies.md#a-kind-first
    enum Kind: Int32, Sendable {
        case absolute = 0
        case proportional = 1
    }

    /// The kind, then the four numbers.
    public var memberValue: MemberValue {
        switch self {
        case .absolute(let area):
            return .values([.enumeration(Kind.absolute.rawValue), .numbers([area.x, area.y, area.width, area.height])])
        case .proportional(let area):
            return .values([
                .enumeration(Kind.proportional.rawValue), .numbers([area.x, area.y, area.width, area.height]),
            ])
        }
    }

    /// The area a kind and its four numbers name - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard case .values(let parts) = memberValue, parts.count == 2,
              case .enumeration(let number) = parts[0], let kind = Kind(rawValue: number),
              case .numbers(let numbers) = parts[1], numbers.count == 4
        else { return nil }

        let area = Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        switch kind {
        case .absolute: self = .absolute(area)
        case .proportional: self = .proportional(area)
        }
    }
}
