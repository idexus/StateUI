// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A handler for an event that hands it a value, and its gate: what a composed control keeps for an element it makes.
struct GatedValueHandler<Value> {
    let run: ValueEventHandler<Value>
    let gate: HandlerGate

    init(run: @escaping ValueEventHandler<Value>, gate: HandlerGate) {
        self.run = run
        self.gate = gate
    }

    /// A step: a handler that does not await, which passes no gate.
    /// Design: docs/design/core/runs.md#a-step
    init(step: @escaping @MainActor (Value) throws -> Void) {
        self.init(run: { try step($0) }, gate: .own(.runConcurrently))
    }

    /// The handler run with `value`, through the same gate.
    @MainActor func given(_ value: Value) -> GatedHandler {
        GatedHandler(run: { try await run(value) }, gate: gate)
    }
}
