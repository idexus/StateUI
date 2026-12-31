// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Bool: PersistentValue {
    /// True or false.
    public static var persistentKind: PersistentKind { .bool }

    /// The value, as a host is handed it.
    public var persistentValue: MemberValue { .bool(self) }

    /// The value back from the host, or nil for anything that is not a
    /// boolean.
    /// - Parameter persistentValue: what the host read out of the store.
    public init?(persistentValue: MemberValue) {
        guard case .bool(let value) = persistentValue else { return nil }

        self = value
    }
}
