// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The rules views declare for how a state's destinations travel - `.motionLaw(_:for:)` - by the binding each names.
/// A declaration stands while its view does, opens no channel, and is weighed with the others once a render.
/// Design: docs/design/core/journeys.md#a-rule-for-a-binding
@MainActor
final class MotionRules {
    /// What a rule is declared for: a state, or one part of it - what the binding lends.
    struct Key: Hashable {
        let state: ObjectIdentifier
        let part: PartIdentity?
    }

    /// One rule as a view wrote it.
    struct Declaration {
        let key: Key
        let motion: MotionLaw

        /// The state the binding lends from, known weakly: what is told when its rules come to disagree.
        weak var owner: (any AnyStateStorage)?
    }

    /// What the declarations for one key come to.
    enum Rule: Equatable {
        case none
        case one(MotionLaw)
        case conflict

        /// This rule and `other` weighed as one: the motion they share, or a conflict.
        func with(_ other: Rule) -> Rule {
            switch (self, other) {
            case (.conflict, _), (_, .conflict): .conflict
            case (.none, let rule), (let rule, .none): rule
            case (.one(let mine), .one(let theirs)): mine == theirs ? self : .conflict
            }
        }
    }

    /// Who declares what: each element's rules, with where it stands as an author is told it.
    private var declaring: [ObjectIdentifier: (place: String, rules: [Declaration])] = [:]

    /// The motions declared for each key, by the element declaring, and the keys changed since they were weighed,
    /// in the order they changed.
    private var declared: [Key: [ObjectIdentifier: MotionLaw]] = [:]
    private var touched: [Key] = []

    /// What each key's declarations came to as the last render ended - a part's weighed with its whole state's.
    private var settled: [Key: Rule] = [:]

    /// The state each key was declared from.
    private var owners: [Key: Owner] = [:]

    private struct Owner {
        weak var storage: (any AnyStateStorage)?
    }

    /// Forgets every rule, for the tests.
    func clear() {
        (declaring, declared, touched, settled, owners) = ([:], [:], [], [:], [:])
    }

    /// The rules the element `element`, standing at `place`, declares now: what it declared before goes.
    func declare(_ rules: [Declaration], by element: ObjectIdentifier, at place: String) {
        let before = declaring[element]?.rules ?? []
        guard before.count != rules.count || !zip(before, rules).allSatisfy({ $0.key == $1.key && $0.motion == $1.motion })
        else { return }

        retract(element)
        guard !rules.isEmpty else { return }

        declaring[element] = (place, rules)
        for rule in rules {
            declared[rule.key, default: [:]][element] = rule.motion
            owners[rule.key] = Owner(storage: rule.owner)
            touched.append(rule.key)
        }
    }

    /// The element `element` left: its rules with it.
    func retract(_ element: ObjectIdentifier) {
        guard let gone = declaring.removeValue(forKey: element) else { return }

        for rule in gone.rules {
            declared[rule.key]?[element] = nil
            if declared[rule.key]?.isEmpty == true { declared[rule.key] = nil }
            touched.append(rule.key)
        }
    }

    /// Weighs the rules changed since the last render, once its whole pass is done: two places switching together
    /// never pass through a disagreement. A key come to disagree is said, with both places, and its state told.
    func settle() {
        guard !touched.isEmpty else { return }

        // A whole state's rule changed: every part of it is weighed again.
        var changed: [Key] = []
        for key in touched {
            let keys = key.part == nil ? [key] + declared.keys.filter { $0.state == key.state && $0.part != nil }
                .sorted { "\($0.part!)" < "\($1.part!)" } : [key]
            for key in keys where !changed.contains(key) { changed.append(key) }
        }
        touched = []

        for key in changed {
            let rule = weighed(key)
            let before = settled[key] ?? .none
            settled[key] = rule == .none ? nil : rule

            guard rule == .conflict, before != .conflict else { continue }

            complain(disagreement(on: key))
            owners[key]?.storage?.rulesDisagree(on: key.part)
        }
    }

    /// What the rules for the part `part` of `state` - the whole state where nil - came to as the last render
    /// ended: a part nothing declares for goes by its whole state's.
    func rule(of state: ObjectIdentifier, part: PartIdentity?) -> Rule {
        if let part, let own = standing(Key(state: state, part: part)) { return own }

        return standing(Key(state: state, part: nil)) ?? .none
    }

    /// The rule settled for `key`, while the state it was declared from stands: an identity is another state's
    /// once that one is gone.
    private func standing(_ key: Key) -> Rule? {
        guard let rule = settled[key] else { return nil }
        guard owners[key]?.storage != nil else {
            settled[key] = nil
            return nil
        }
        return rule
    }

    /// The declarations for `key` as they stand now, a part's weighed with its whole state's.
    private func weighed(_ key: Key) -> Rule {
        let own = Self.one(of: declared[key])
        guard key.part != nil else { return own }

        return own.with(Self.one(of: declared[Key(state: key.state, part: nil)]))
    }

    private static func one(of motions: [ObjectIdentifier: MotionLaw]?) -> Rule {
        guard let motions, let first = motions.values.first else { return .none }

        return motions.values.allSatisfy { $0 == first } ? .one(first) : .conflict
    }

    /// The disagreement on `key`, naming every place that declares for it and for its whole state.
    private func disagreement(on key: Key) -> String {
        let keys = key.part == nil ? [key] : [key, Key(state: key.state, part: nil)]
        let places = declaring.values
            .filter { place in place.rules.contains { keys.contains($0.key) } }
            .map(\.place).sorted()
        let name = owners[key]?.storage?.origin ?? "a state"

        return "Views declare different motions for `\(name)\(key.part.map { "\($0)" } ?? "")` with `.motionLaw(_:for:)`: "
            + places.joined(separator: ", ") + ". Until they agree its writes land at once, and a movement of it "
            + "is refused."
    }
}
