// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The laws views declare for how a state's destinations travel - `.motionLaw(_:for:)` - by the binding each names.
/// A declaration stands while its view does, opens no channel, and is weighed with the others once a render.
/// Design: docs/design/core/journeys.md#a-law-for-a-binding
@MainActor
final class MotionLaws {
    /// What a law is declared for: a state, or one part of it - what the binding lends.
    struct Key: Hashable {
        let state: ObjectIdentifier
        let part: PartIdentity?
    }

    /// One law as a view wrote it.
    struct Declaration {
        let key: Key
        let motion: MotionLaw

        /// The state the binding lends from, known weakly: what is told when its laws come to disagree.
        weak var owner: (any AnyStateStorage)?
    }

    /// What the declarations for one key come to.
    enum Declared: Equatable {
        case none
        case one(MotionLaw)
        case conflict

        /// This law and `other` weighed as one: the motion they share, or a conflict.
        func with(_ other: Declared) -> Declared {
            switch (self, other) {
            case (.conflict, _), (_, .conflict): .conflict
            case (.none, let law), (let law, .none): law
            case (.one(let mine), .one(let theirs)): mine == theirs ? self : .conflict
            }
        }
    }

    /// Who declares what: each element's laws, with where it stands as an author is told it.
    private var declaring: [ObjectIdentifier: (place: String, laws: [Declaration])] = [:]

    /// The motions declared for each key, by the element declaring, and the keys changed since they were weighed,
    /// in the order they changed.
    private var declared: [Key: [ObjectIdentifier: MotionLaw]] = [:]
    private var touched: [Key] = []

    /// What each key's declarations came to as the last render ended - a part's weighed with its whole state's.
    private var settled: [Key: Declared] = [:]

    /// The state each key was declared from.
    private var owners: [Key: Owner] = [:]

    private struct Owner {
        weak var storage: (any AnyStateStorage)?
    }

    /// Forgets every law, for the tests.
    func clear() {
        (declaring, declared, touched, settled, owners) = ([:], [:], [], [:], [:])
    }

    /// The laws the element `element`, standing at `place`, declares now: what it declared before goes.
    func declare(_ laws: [Declaration], by element: ObjectIdentifier, at place: String) {
        let before = declaring[element]?.laws ?? []
        guard before.count != laws.count || !zip(before, laws).allSatisfy({ $0.key == $1.key && $0.motion == $1.motion })
        else { return }

        retract(element)
        guard !laws.isEmpty else { return }

        declaring[element] = (place, laws)
        for law in laws {
            declared[law.key, default: [:]][element] = law.motion
            owners[law.key] = Owner(storage: law.owner)
            touched.append(law.key)
        }
    }

    /// The element `element` left: its laws with it.
    func retract(_ element: ObjectIdentifier) {
        guard let gone = declaring.removeValue(forKey: element) else { return }

        for law in gone.laws {
            declared[law.key]?[element] = nil
            if declared[law.key]?.isEmpty == true { declared[law.key] = nil }
            touched.append(law.key)
        }
    }

    /// Weighs the laws changed since the last render, once its whole pass is done: two places switching together
    /// never pass through a disagreement. A key come to disagree is said, with both places, and its state told.
    func settle() {
        guard !touched.isEmpty else { return }

        // A whole state's law changed: every part of it is weighed again.
        var changed: [Key] = []
        for key in touched {
            let keys = key.part == nil ? [key] + declared.keys.filter { $0.state == key.state && $0.part != nil }
                .sorted { "\($0.part!)" < "\($1.part!)" } : [key]
            for key in keys where !changed.contains(key) { changed.append(key) }
        }
        touched = []

        for key in changed {
            let law = weighed(key)
            let before = settled[key] ?? .none
            settled[key] = law == .none ? nil : law

            guard law == .conflict, before != .conflict else { continue }

            complain(disagreement(on: key))
            owners[key]?.storage?.lawsDisagree(on: key.part)
        }
    }

    /// What the laws for the part `part` of `state` - the whole state where nil - came to as the last render
    /// ended: a part nothing declares for goes by its whole state's.
    func declared(for state: ObjectIdentifier, part: PartIdentity?) -> Declared {
        if let part, let own = standing(Key(state: state, part: part)) { return own }

        return standing(Key(state: state, part: nil)) ?? .none
    }

    /// The law settled for `key`, while the state it was declared from stands: an identity is another state's
    /// once that one is gone.
    private func standing(_ key: Key) -> Declared? {
        guard let law = settled[key] else { return nil }
        guard owners[key]?.storage != nil else {
            settled[key] = nil
            return nil
        }
        return law
    }

    /// The declarations for `key` as they stand now, a part's weighed with its whole state's.
    private func weighed(_ key: Key) -> Declared {
        let own = Self.one(of: declared[key])
        guard key.part != nil else { return own }

        return own.with(Self.one(of: declared[Key(state: key.state, part: nil)]))
    }

    private static func one(of motions: [ObjectIdentifier: MotionLaw]?) -> Declared {
        guard let motions, let first = motions.values.first else { return .none }

        return motions.values.allSatisfy { $0 == first } ? .one(first) : .conflict
    }

    /// The disagreement on `key`, naming every place that declares for it and for its whole state.
    private func disagreement(on key: Key) -> String {
        let keys = key.part == nil ? [key] : [key, Key(state: key.state, part: nil)]
        let places = declaring.values
            .filter { place in place.laws.contains { keys.contains($0.key) } }
            .map(\.place).sorted()
        let name = owners[key]?.storage?.origin ?? "a state"

        return "Views declare different motions for `\(name)\(key.part.map { "\($0)" } ?? "")` with `.motionLaw(_:for:)`: "
            + places.joined(separator: ", ") + ". Until they agree its writes land at once, and a movement of it "
            + "is refused."
    }
}
