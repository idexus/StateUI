// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension String: PersistentValue {
    /// Text.
    public static var persistentKind: PersistentKind { .string }

    /// The value, as a host is handed it.
    public var persistentValue: MemberValue { .string(self) }

    /// The value back from the host, or nil for anything that is not text.
    /// - Parameter persistentValue: what the host read out of the store.
    public init?(persistentValue: MemberValue) {
        guard case .string(let value) = persistentValue else { return nil }

        self = value
    }
}
