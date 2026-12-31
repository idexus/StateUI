// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One stored property of a composed view, as the differ can compare it - what
/// decides, beside its reads, whether the view is built again or carried.
/// Design: docs/design/core/identity-and-diffing.md#what-a-view-was-built-with
@MainActor
enum Input {
    /// A value that says whether it equals another.
    case value(any Equatable)

    /// An object, by identity.
    case reference(ObjectIdentifier)

    /// A state lent to the view: the storage it lends, and which part of it.
    case borrowed(ObjectIdentifier, AnyHashable?)

    /// A state the view owns, compared by the storage it holds - AFTER
    /// adoption, which is when the box knows.
    case box(StateBox)

    /// An `@Environment` slot, compared by what it resolved to.
    case slot(EnvironmentSlot)

    /// How many parts a container of values has.
    case parts(Int)

    /// A closure, a built node, anything nothing can compare.
    case opaque

    /// Whether every input matches its predecessor, path for path.
    static func same(
        _ fresh: [(path: PathNumber, input: Input)],
        _ kept: [(path: PathNumber, input: Input)]
    ) -> Bool {
        guard fresh.count == kept.count else { return false }

        for (now, then) in zip(fresh, kept) {
            guard now.path == then.path, matches(now.input, then.input) else { return false }
        }

        return true
    }

    /// The first input that does not match, by its property's name in `names` - the reason an
    /// inspector gives for a build.
    static func difference(
        _ fresh: [(path: PathNumber, input: Input)],
        _ kept: [(path: PathNumber, input: Input)],
        names: [PathNumber: String]
    ) -> String? {
        guard fresh.count == kept.count else { return "set of properties" }

        for (now, then) in zip(fresh, kept) where now.path != then.path
            || !matches(now.input, then.input) {
            let name = BuildScope.readable(names[now.path] ?? "")

            if case .opaque = now.input {
                return "\(name), which cannot be compared"
            }

            return name
        }

        return nil
    }

    /// Whether one input matches its predecessor.
    private static func matches(_ now: Input, _ then: Input) -> Bool {
        switch (now, then) {
        case let (.value(a), .value(b)):
            return equal(a, b)
        case let (.reference(a), .reference(b)):
            return a == b
        case let (.borrowed(a, partA), .borrowed(b, partB)):
            return a == b && partA == partB
        case let (.box(a), .box(b)):
            return a.lender === b.lender
        case let (.slot(a), .slot(b)):
            return a.filled === b.filled
        case let (.parts(a), .parts(b)):
            return a == b
        default:
            return false
        }
    }

    /// Equality across the existential, opened on the first value's type.
    private static func equal(_ a: any Equatable, _ b: any Equatable) -> Bool {
        func open<Value: Equatable>(_ a: Value) -> Bool {
            (b as? Value).map { $0 == a } ?? false
        }

        return open(a)
    }
}
