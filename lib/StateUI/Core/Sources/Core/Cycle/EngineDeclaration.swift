// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An engine as the tree carries it, before the differ numbers it; its closure captured the view by value.
/// Design: docs/design/core/cycle.md#engines
@MainActor
struct EngineDeclaration {
    /// The states whose being written is a reason to run it.
    let follows: [any EngineWatch]

    /// The states it follows by their channels: each state's channel has it for a consumer while its element stands.
    var consumes: [ConsumedChannel] = []

    /// The conversions of the derived states it follows, held: its element wears them (channels.md).
    var converting: [Conversion] = []

    /// The state it animates as its declared animator, weighed with what else views declare for that state.
    var animates: AnimatorDeclaration? = nil

    /// Where it comes in the order, ascending.
    let priority: Double

    /// The arithmetic.
    let run: @MainActor (EngineCycle) -> EngineAnswer
}
