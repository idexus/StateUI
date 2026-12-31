// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Double: PersistentValue {
    /// A number with a fraction.
    public static var persistentKind: PersistentKind { .number }

    /// The value, as a host is handed it.
    public var persistentValue: MemberValue { .number(self) }

    /// The value back from the host, or nil for anything that is not a number.
    /// - Parameter persistentValue: what the host read out of the store.
    public init?(persistentValue: MemberValue) {
        guard case .number(let value) = persistentValue else { return nil }

        self = value
    }
}
