// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where kept state lives on this side: the host's reader of its store, the storage for each key, and the keys
/// waiting to be saved.
@MainActor
final class PersistentStore {
    /// The one store: a process has one host.
    static let shared = PersistentStore()

    /// What reads a key out of the platform's store as the host gave it - a key's name and kind to its value, nil
    /// where the store holds none; nil before the host gave one.
    private var reader: (@MainActor (String, PersistentKind) -> MemberValue?)?

    /// The storage standing for each key, the type it keeps, and the typed write that lands a read value in it - the
    /// first state to claim a key puts its own here.
    private var storages: [InternedName: (storage: AnyObject, type: ObjectIdentifier, kind: PersistentKind,
                                     land: @MainActor (MemberValue) -> Void)] = [:]

    /// The keys written since the last take, each with its last value.
    private var waiting: [InternedName: MemberValue] = [:]

    /// The host's reader of its store came: each key claimed before it takes what the store holds now.
    /// Design: docs/design/core/state.md#kept-state
    func reads(_ reader: @escaping @MainActor (String, PersistentKind) -> MemberValue?) {
        self.reader = reader
        for (key, standing) in storages.sorted(by: { $0.key < $1.key }) {
            if let held = reader(key.name, standing.kind) { standing.land(held) }
        }
    }

    /// The storage this key means: the one standing, or the offered one adopted, with what the store holds read
    /// into it now - or once the host's reader comes.
    /// Design: docs/design/core/state.md#kept-state
    func claim<Value>(
        _ key: PersistentKey<Value>,
        orAdopt storage: AnyObject,
        landing land: @escaping @MainActor (MemberValue) -> Void
    ) -> AnyObject {
        if let standing = storages[key.key] {
            // Two keys of one name and two types would write each other's value.
            precondition(
                standing.type == ObjectIdentifier(Value.self),
                "'\(key.name)' is declared as a key of two types: one name, one value")
            return standing.storage
        }

        storages[key.key] = (storage, ObjectIdentifier(Value.self), Value.persistentKind, land)

        if let held = reader?(key.name, Value.persistentKind) {
            land(held)
        }

        return storage
    }

    /// Marks a key for saving with its value and asks the host for a turn to take it.
    /// Design: docs/design/core/state.md#kept-state
    func record<Value>(_ key: PersistentKey<Value>, _ value: MemberValue) {
        waiting[key.key] = value
        UIThreadExecutor.shared.askForTurn()
    }

    /// How many keys are waiting - work the host takes whether or not a render was
    /// asked for.
    var pending: Int { waiting.count }

    /// The keys waiting, sorted by name, taken.
    func takeWaiting() -> [(name: String, value: MemberValue)] {
        let taken = waiting.sorted { $0.key < $1.key }
        waiting.removeAll(keepingCapacity: true)
        return taken.map { (name: $0.key.name, value: $0.value) }
    }

    /// Forgets everything, for tests building many sessions in one process.
    func forgetAll() {
        reader = nil
        storages.removeAll()
        waiting.removeAll()
    }
}
