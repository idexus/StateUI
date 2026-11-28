// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension ElementID {
    /// The key as an event carries it: an author's name as its text, a counted key as its number.
    @_spi(Host) public var memberValue: MemberValue {
        switch self {
        case .named(let name): .string(name)
        case .numbered(let number): .number(Double(number))
        }
    }
}
