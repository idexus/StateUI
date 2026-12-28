// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A gate kept in a state or a model, shared by every handler and task written with it - from one control, several,
/// or code - which says whether a run is under way through it. A handler given a policy alone has a gate of its own.
///
///     @State private var document = Gate(.ignoreWhileRunning)
///
///     Button("Save", policy: .through(document)) { try await model.save() }.isEnabled(!document.isBusy)
///     Button("Delete", policy: .through(document)) { try await model.delete() }.isEnabled(!document.isBusy)
///
///     func autosave() { Task(gate: document) { try await model.save() } }
///
/// An element leaving ends its own runs alone: the others' through the gate go on.
/// Design: docs/design/core/runs.md#a-gate
@MainActor
public final class Gate {
    /// What an event or a task does while a run is under way through the gate.
    public nonisolated let policy: GatePolicy

    /// Whether a run is under way through the gate, or waits to start: a state, read to dim a control or show
    /// progress while the work goes on.
    public private(set) var isBusy: Bool {
        get { _isBusy }
        set { _isBusy = newValue }
    }

    @State private var _isBusy = false

    /// A gate of `policy`, shared by every handler and task written with it.
    /// Pass `.through(existing)` directly to a handler. Wrapping it in a new gate creates independent
    /// work and reports `UNSHARED_GATE`.
    public init(_ policy: GatePolicy) {
        if policy.gate != nil { complain(Self.throughAnother, code: .unsharedGate) }
        self.policy = policy.ownWord
        runs.busyChanged = { [weak self] busy in
            HandlerRun.$current.withValue(nil) { self?.isBusy = busy }
        }
    }

    /// What is said of a gate made to pass through another: a gate says what its own events do.
    static let throughAnother = "A Gate says its own policy: made with .through(gate) it does as that gate does and "
        + "shares nothing with it. Write the handler's policy: .through(gate) instead"

    /// The runs under way through the gate.
    let runs = GateRuns()

    /// Who starts the runs of tasks written with the gate: no element, so no element leaving ends them.
    let tasks = RunOwner()
}
