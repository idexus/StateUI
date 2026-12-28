// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Int: PersistentValue {
    /// A whole number.
    public static var persistentKind: PersistentKind { .integer }

    /// Small integers keep the numeric representation. Beyond the range where every integer
    /// fits a Double, the value crosses to the store as decimal digits.
    public var persistentValue: MemberValue {
        isPastExactNumbers ? .string(String(self)) : .number(Double(self))
    }

    /// Reads an integer without rounding. A fraction or a value outside this platform's range fails.
    public init?(persistentValue: MemberValue) {
        switch persistentValue {
        case .number(let value): self.init(exactly: value)
        case .string(let digits): self.init(digits)
        default: return nil
        }
    }
}
