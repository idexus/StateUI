// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A value a store kept that lays itself over the value its state declares, rather than standing in its place: a
/// workspace's layout keeps the openings today's declaration makes and none it no longer names.
/// Design: docs/design/core/state.md#kept-state
protocol LaidOverDeclaration {
    /// This kept value laid over `declared`, the value the state's declaration gives it.
    func laid(over declared: Self) -> Self
}

extension LaidOverDeclaration {
    /// This value laid over `declared` where that is of its own type; nil for any other.
    func laid(overAny declared: Any) -> Any? {
        (declared as? Self).map { laid(over: $0) }
    }
}
