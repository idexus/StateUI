// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which part of a state a binding reaches, as it was written: every step of the road from the whole - a property,
/// an element - so `$rows[0].title` and `$rows[1].title` are two parts, and `$a.b.c` is not `$a.d.c`. It crosses
/// threads with a post, which waits under it.
/// Design: docs/design/core/state.md#parts-of-a-state
struct PartPath: Hashable, Sendable {
    private let steps: [any Hashable & Sendable]

    /// The part `step` reaches from `whole` - from the state itself where `whole` is nil.
    static func step(_ step: any Hashable & Sendable, from whole: PartPath?) -> PartPath {
        PartPath(steps: (whole?.steps ?? []) + [step])
    }

    /// Whether `other` is shown to be `part` or a part of it - the whole, nil, holds every part. A part reached by
    /// other steps than its whole's is not shown to be covered.
    static func covers(_ part: PartPath?, _ other: PartPath?) -> Bool {
        guard let part else { return true }
        guard let other, other.steps.count >= part.steps.count else { return false }

        for index in part.steps.indices where boxed(part.steps[index]) != boxed(other.steps[index]) { return false }
        return true
    }

    static func == (one: PartPath, other: PartPath) -> Bool {
        guard one.steps.count == other.steps.count else { return false }

        for index in one.steps.indices where boxed(one.steps[index]) != boxed(other.steps[index]) { return false }
        return true
    }

    func hash(into hasher: inout Hasher) {
        for step in steps { hasher.combine(Self.boxed(step)) }
    }

    /// One step as a value any other compares with.
    private static func boxed<Step: Hashable>(_ step: Step) -> AnyHashable {
        AnyHashable(step)
    }
}

/// Which part of a state a road reaches, however it was written: properties one after another are one key path, so
/// `$a.b.c` and `$a[dynamicMember: \.b.c]` are one part. The UI thread's: what a part's source is found by.
/// Design: docs/design/core/state.md#parts-of-a-state
struct PartIdentity: Hashable, CustomStringConvertible {
    /// Each run of properties as one key path, each element as its index.
    private var stretches: [AnyHashable] = []

    /// The identity of the part `step` reaches from this one.
    func stepping(_ step: AnyHashable) -> PartIdentity {
        var next = self

        if let property = step.base as? AnyKeyPath, let before = stretches.last?.base as? AnyKeyPath,
           let joined = before.appending(path: property) {
            next.stretches[next.stretches.count - 1] = AnyHashable(joined)
        } else {
            next.stretches.append(step)
        }
        return next
    }

    /// The one run of properties the part is reached by from the state itself; nil where an element stands on the
    /// way, or the part is the whole.
    var properties: AnyKeyPath? {
        stretches.count == 1 ? stretches[0].base as? AnyKeyPath : nil
    }

    /// The road as an author writes it after the state's name.
    var description: String {
        stretches.map { stretch in
            guard let property = stretch.base as? AnyKeyPath else { return "[\(stretch.base)]" }

            // A key path says its root's type before the first property.
            let written = String(describing: property)
            return written.firstIndex(of: ".").map { String(written[$0...]) } ?? written
        }.joined()
    }
}
