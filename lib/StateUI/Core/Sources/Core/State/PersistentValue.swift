// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A value a `@State` can be KEPT as.
///
/// Conformed to by `Bool`, `Int`, `Double` and `String` - what a platform's own
/// settings store holds, which is deliberately the whole list: kept state lives
/// where the rest of the application's settings live, so it can only be what
/// that store can hold.
///
/// An enum over one of those four is one line, the raw value carrying it:
///
///     enum Appearance: String, PersistentValue { case light, dark, system }
///
/// Anything larger belongs in a model the application saves itself. A struct
/// squeezed through this as text would be a format nobody versioned.
public protocol PersistentValue {
    /// Which of the four this is - what the host reads the store with.
    static var persistentKind: PersistentKind { get }

    /// The value handed to the host. For integers use `Int.persistentValue` to keep every digit.
    var persistentValue: MemberValue { get }

    /// The value back from the host, or nil when the store held something
    /// else - an entry written by an older version of the application under
    /// the same name. The state then keeps its declared value.
    /// Delegate integer decoding to `Int(persistentValue:)`. It accepts both supported representations.
    /// - Parameter persistentValue: what the host read out of the store.
    init?(persistentValue: MemberValue)
}

extension PersistentValue where Self: RawRepresentable, Self.RawValue: PersistentValue {
    /// Whatever the raw value is - an enum is kept as the thing it is spelled
    /// with.
    public static var persistentKind: PersistentKind { RawValue.persistentKind }

    /// The raw value, as a host is handed it.
    public var persistentValue: MemberValue { rawValue.persistentValue }

    /// The case the stored raw value names, or nil when it names none - a case
    /// removed since the value was written, which is the ordinary way an
    /// application's vocabulary changes between releases.
    /// - Parameter persistentValue: what the host read out of the store.
    public init?(persistentValue: MemberValue) {
        guard let raw = RawValue(persistentValue: persistentValue) else { return nil }

        self.init(rawValue: raw)
    }
}
