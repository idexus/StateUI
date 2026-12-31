// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The name a piece of state is kept under, typed by the value it keeps.
///
///     extension PersistentKey where Value == Int {
///         static let lastGroup = PersistentKey("com.example.lastGroup")
///     }
///
///     @State(persistentKey: .lastGroup) private var group = 0
///
/// The name sits in the platform's settings beside whatever else the app keeps
/// there, so a reverse-DNS prefix keeps it apart. A state of another type than
/// the key's does not compile.
public struct PersistentKey<Value: PersistentValue>: Hashable, Sendable, CustomStringConvertible {
    /// The name in the store - what the host reads and writes under.
    public var name: String { key.name }

    /// The name and the number the key is worked by (`InternedName`).
    let key: InternedName

    /// A key from its name in the platform's store, the application's own.
    public init(_ name: String) {
        key = InternedName(name)
    }

    /// The name, so an interpolated diagnostic prints it plainly.
    public var description: String { name }
}
