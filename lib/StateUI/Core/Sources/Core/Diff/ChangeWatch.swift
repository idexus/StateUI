// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One value a view watches and what to run when it moves; the comparison is captured where its type was known.
struct ChangeWatch {
    /// The value as this render wrote it.
    let value: Any

    /// Whether a stored value equals this one; nil where the types differ, a slot changed hands that starts over.
    let matches: (Any) -> Bool?

    /// What to run, given the old value and the new one.
    let run: ErasedChangeHandler

    /// What a change does while a run is under way.
    let policy: GatePolicy
    let debounce: Duration

    /// A watch on one value. Written by `.onChanged`, never by hand.
    init<Value: Equatable>(_ value: Value, policy: GatePolicy, debounce: Duration = .zero, run: @escaping ErasedChangeHandler) {
        self.value = value
        self.matches = { stored in (stored as? Value).map { $0 == value } }
        self.policy = policy
        self.debounce = debounce
        self.run = run
    }

    /// A watch whose handler is a step: one that does not await, which passes no gate.
    /// Design: docs/design/core/runs.md#a-step
    init<Value: Equatable>(_ value: Value, step: @escaping @MainActor (Any, Any) throws -> Void) {
        self.init(value, policy: .ungated) { old, new in try step(old, new) }
    }
}
