// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One handler written for an event, and the gate it passes through.
/// Design: docs/design/core/runs.md#the-runs-of-a-handler
struct GatedHandler {
    let run: EventHandler
    let policy: GatePolicy

    /// What the event must carry for the handlers beside this one to run, where this one says only that: the element's
    /// own say of an event that changes nothing; nil for a handler that runs.
    /// Design: docs/design/core/runs.md#an-event-that-changes-nothing
    let admits: (@MainActor ([MemberValue]?) -> Bool)?

    /// The member whose binding it writes, given up with it as a later modifier sets the member; nil for what an author
    /// hears and for a report.
    /// Design: docs/design/views/bindings.md#a-later-modifier-wins
    var binding: PropertyKey?

    init(run: @escaping EventHandler, policy: GatePolicy) {
        self.run = run
        self.policy = policy
        admits = nil
    }

    /// Says only whether an event carrying a payload runs its handlers: it runs nothing itself, takes no gate.
    init(admitting admits: @escaping @MainActor ([MemberValue]?) -> Bool) {
        run = {}
        policy = .ungated
        self.admits = admits
    }

    /// A step: a handler that does not await, which passes no gate.
    /// Design: docs/design/core/runs.md#a-step
    init(step: @escaping @MainActor () throws -> Void) {
        self.init(run: { try step() }, policy: .ungated)
    }
}

/// A handler a walk found, with its gate and who starts it; no owner for a farewell.
struct FoundHandler {
    let run: EventHandler
    let policy: GatePolicy
    let owner: RunOwner?
    let debounce: Duration

    init(run: @escaping EventHandler, policy: GatePolicy, owner: RunOwner?, debounce: Duration = .zero) {
        self.run = run
        self.policy = policy
        self.owner = owner
        self.debounce = debounce
    }

    /// A run that passes no gate: an element's arrival or farewell, which comes once.
    init(run: @escaping EventHandler, owner: RunOwner?) {
        self.init(run: run, policy: .ungated, owner: owner)
    }
}
