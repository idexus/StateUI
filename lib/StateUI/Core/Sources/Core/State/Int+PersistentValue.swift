// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Int: PersistentValue {
    /// A whole number.
    public static var persistentKind: PersistentKind { .integer }

    /// The value, as a host is handed it - a Double, as everything numeric
    /// here does.
    public var persistentValue: MemberValue { .number(Double(self)) }

    /// The value back from the host, or nil for anything that is not a number an `Int` holds.
    /// - Parameter persistentValue: what the host read out of the store.
    public init?(persistentValue: MemberValue) {
        guard case .number(let value) = persistentValue, let whole = Int(nearest: value) else { return nil }

        self = whole
    }
}
