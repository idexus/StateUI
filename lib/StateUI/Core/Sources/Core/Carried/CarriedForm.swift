// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What one state holds on the image: numbers, one lane each, or text. This
/// library's own.
public enum CarriedForm: Equatable, Sendable {
    /// Plain numbers, in a stated order - what almost everything is.
    case lanes([Double])

    /// Text, which has no lanes: it is dirty or it is not.
    case string(String)
}

extension CarriedForm {
    /// The member's value it stands for, `kind` saying what its lanes are - each type reading them as it laid
    /// them; nothing for lanes with none, or with nothing saying what they are.
    @_spi(Host) public func memberValue(as kind: LaneKind?) -> MemberValue? {
        let lanes: [Double]
        switch self {
        case .string(let text): return .string(text)
        case .lanes(let carried): lanes = carried
        }
        guard !lanes.isEmpty, let kind else { return nil }

        switch kind {
        case .number:
            return lanes.count == 1 ? .number(lanes[0]) : .numbers(lanes)
        case .bool:
            return Bool(carried: self)?.memberValue
        case .choice:
            return Int32(exactly: lanes[0].rounded()).map(MemberValue.enumeration)
        case .color:
            return Color(carried: self)?.memberValue
        case .material:
            return Material.memberValue(lanes: lanes)
        }
    }
}
