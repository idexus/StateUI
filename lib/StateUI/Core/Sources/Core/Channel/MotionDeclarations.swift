// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What views declare of how a state's destinations travel, by the binding each names: a law,
/// `.motionLaw(_:for:)`, or the engine that animates the state, `engine(animating:)`. A declaration stands while its
/// view does, opens no channel, and is weighed with the others once a render.
/// Design: docs/design/core/channels.md#a-law-for-a-binding
@MainActor
final class MotionDeclarations {
    /// What a declaration is for: a state, or one part of it - what the binding lends.
    struct Key: Hashable {
        let state: ObjectIdentifier
        let part: PartIdentity?
    }

    /// What a view declares to move a state: a law the host animates it under, or an engine of the application's, by
    /// the number it is armed under - two engines are never one.
    enum Mover: Equatable {
        case law(MotionLaw)
        case animator(Int)

        var isAnimator: Bool {
            if case .animator = self { return true }

            return false
        }
    }

    /// One declaration as a view wrote it.
    struct Declaration {
        let key: Key
        let mover: Mover

        /// The state the binding lends from, known weakly: what is told when its declarations come to disagree.
        weak var owner: (any AnyStateStorage)?
    }

    /// What the declarations for one key come to.
    enum Settled: Equatable {
        case none
        case one(MotionLaw)
        case animator(Int)
        case conflict

        /// This and `other` weighed as one: what they share, or a conflict.
        func with(_ other: Settled) -> Settled {
            switch (self, other) {
            case (.none, let declared), (let declared, .none): declared
            default: self == other ? self : .conflict
            }
        }

        /// The engine that animates the state, where the declarations come to one.
        var engine: Int? {
            if case .animator(let id) = self { return id }

            return nil
        }
    }

    /// Who declares what: each element's laws, with where it stands as an author is told it.
    private var declaring: [ObjectIdentifier: (place: String, laws: [Declaration])] = [:]

    /// What is declared for each key, by the element declaring, and the keys changed since they were weighed,
    /// in the order they changed.
    private var declared: [Key: [ObjectIdentifier: [Mover]]] = [:]
    private var touched: [Key] = []

    /// What each key's declarations came to as the last render ended - a part's weighed with its whole state's.
    private var settled: [Key: Settled] = [:]

    /// Each state declared for, by its identity - the whole of it and every part.
    private var owners: [ObjectIdentifier: Owner] = [:]

    private struct Owner {
        weak var storage: (any AnyStateStorage)?
    }

    /// How many states it keeps for - what a test asks.
    var knownStates: Int { owners.count }

    /// Forgets every law, for the tests.
    func clear() {
        (declaring, declared, touched, settled, owners) = ([:], [:], [], [:], [:])
    }

    /// The laws the element `element`, standing at `place`, declares now: what it declared before goes.
    func declare(_ laws: [Declaration], by element: ObjectIdentifier, at place: String) {
        let before = declaring[element]?.laws ?? []
        // The same laws for the same states are nothing new; one for another state at a gone one's identity is.
        guard before.count != laws.count
            || !zip(before, laws).allSatisfy({ $0.key == $1.key && $0.mover == $1.mover && $0.owner === $1.owner })
        else { return }

        retract(element)
        guard !laws.isEmpty else { return }

        declaring[element] = (place, laws)
        for law in laws {
            // A law written after another for the same binding takes its place; every animator stands.
            var movers = declared[law.key]?[element] ?? []
            if !law.mover.isAnimator { movers.removeAll { !$0.isAnimator } }
            declared[law.key, default: [:]][element] = movers + [law.mover]
            owners[law.key.state] = Owner(storage: law.owner)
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

    /// Weighs what changed since the last render, once its whole pass is done: two places switching together never
    /// pass through a disagreement, and an animator replaced never stands beside the one it replaces. A state is
    /// told the engine that animates it as that changes; a key come to disagree is said, with every place, and
    /// its state told.
    func settle() {
        guard !touched.isEmpty else { return }

        forgetTheGone()

        // Anything declared for a state changed: the whole and every part declared or settled for it are weighed
        // again - a part goes by its whole, and the whole's animator by every part.
        var changed: [Key] = []
        for key in touched {
            let parts = Set(declared.keys.filter { $0.state == key.state && $0.part != nil })
                .union(settled.keys.filter { $0.state == key.state && $0.part != nil })
                .sorted { "\($0.part!)" < "\($1.part!)" }
            for key in [Key(state: key.state, part: nil)] + parts where !changed.contains(key) { changed.append(key) }
        }
        touched = []

        // An animator's disagreement is said once, on its whole state, whose words name every place.
        var saidWhole: Set<ObjectIdentifier> = []
        for key in changed {
            let law = weighed(key)
            let before = settled[key] ?? .none
            settled[key] = law == .none ? nil : law

            let storage = owners[key.state]?.storage
            if key.part == nil, before.engine != law.engine {
                storage?.animatorSettled(law.engine, disagreeing: law == .conflict)
            }
            guard law == .conflict, before != .conflict else { continue }

            if key.part == nil, isAnimated(key) { saidWhole.insert(key.state) }
            if key.part == nil || !saidWhole.contains(key.state) { complain(disagreement(on: key)) }
            storage?.lawsDisagree(on: key.part)
        }

        // A state nothing declares for any more, and nothing settled for, is forgotten.
        let kept = Set(declared.keys.map(\.state)).union(settled.keys.map(\.state))
        owners = owners.filter { kept.contains($0.key) }
    }

    /// Forgets every declaration whose state is gone: a tree no walk let go keeps one, and the identity it is keyed
    /// by may come to be another state's.
    private func forgetTheGone() {
        for (element, entry) in declaring where entry.laws.contains(where: { $0.owner == nil }) {
            for law in entry.laws where law.owner == nil {
                declared[law.key]?[element] = nil
                if declared[law.key]?.isEmpty == true { declared[law.key] = nil }
                touched.append(law.key)
            }
            let standing = entry.laws.filter { $0.owner != nil }
            declaring[element] = standing.isEmpty ? nil : (entry.place, standing)
        }
    }

    /// What the laws for the part `part` of `state` - the whole state where nil - came to as the last render
    /// ended: a part nothing declares for goes by its whole state's.
    func declared(for state: ObjectIdentifier, part: PartIdentity?) -> Settled {
        if let part, let own = standing(Key(state: state, part: part)) { return own }

        return standing(Key(state: state, part: nil)) ?? .none
    }

    /// The law settled for `key`, while the state it was declared from stands: an identity is another state's
    /// once that one is gone.
    private func standing(_ key: Key) -> Settled? {
        guard let law = settled[key] else { return nil }
        guard owners[key.state]?.storage != nil else {
            settled[key] = nil
            return nil
        }
        return law
    }

    /// The declarations for `key` as they stand now, a part's weighed with its whole state's. An engine animates
    /// a whole state, so a law for any part of it disagrees with the animator.
    private func weighed(_ key: Key) -> Settled {
        let own = Self.one(of: declared[key])
        guard key.part != nil else {
            let lawsOfParts = own.engine != nil && declared.keys.contains { $0.state == key.state && $0.part != nil }
            return lawsOfParts ? .conflict : own
        }

        return own.with(weighed(Key(state: key.state, part: nil)))
    }

    private static func one(of movers: [ObjectIdentifier: [Mover]]?) -> Settled {
        let all = (movers ?? [:]).values.flatMap { $0 }
        guard let first = all.first else { return .none }
        guard all.allSatisfy({ $0 == first }) else { return .conflict }

        switch first {
        case .law(let motion): return .one(motion)
        // One engine armed under one number is declared once: twice is two.
        case .animator(let id): return all.count == 1 ? .animator(id) : .conflict
        }
    }

    /// The disagreement on `key`, naming every place that declares for it and for its whole state - and, where an
    /// engine animates the state, for any part of it.
    /// Whether an animator is declared for the whole state `key` belongs to.
    private func isAnimated(_ key: Key) -> Bool {
        declared[Key(state: key.state, part: nil)]?.values.joined().contains(where: \.isAnimator) == true
    }

    private func disagreement(on key: Key) -> String {
        let whole = Key(state: key.state, part: nil)
        let animated = isAnimated(key)
        let keys = key.part != nil ? [key, whole] : animated ? declared.keys.filter { $0.state == key.state } : [key]
        let places = declaring.values
            .filter { place in place.laws.contains { keys.contains($0.key) } }
            .map(\.place).sorted()
        let name = "`\(owners[key.state]?.storage?.authorName ?? "a state")\(key.part.map { "\($0)" } ?? "")`"
        let ending = ". Until they agree its writes land at once, and a movement of it is refused."
        guard animated else {
            return "Views declare different motions for \(name) with `.motionLaw(_:for:)`: "
                + places.joined(separator: ", ") + ending
        }

        return "Views disagree on what moves \(name): " + places.joined(separator: ", ") + ". One "
            + "`engine(animating:)` animates a state, and no `.motionLaw(_:for:)` stands beside it" + ending
    }
}
