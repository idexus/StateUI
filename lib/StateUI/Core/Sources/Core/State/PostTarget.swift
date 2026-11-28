// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// What a post writes through: a binding, to a whole state or to a part of one.
@MainActor
protocol PostTarget<Value>: Sendable {
    associatedtype Value

    /// Which part of the state it writes; nil for the whole.
    nonisolated var lent: PartPath? { get }

    /// The value as it stands, without recording a read.
    var standing: Value { get }

    /// Whether what it writes still stands.
    func reaches() -> Bool

    var wrappedValue: Value { get nonmutating set }
}
