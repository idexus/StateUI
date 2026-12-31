// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an event that comes while a run is under way does: `.ignoreWhileRunning`, `.cancelPrevious`,
/// `.waitForPrevious` or `.runConcurrently`, the handler passing a gate of its own - or `.through(gate)`, as the `Gate`
/// says, which every handler and task written with it shares.
/// Design: docs/design/core/runs.md#a-gate
public struct GatePolicy: Equatable, Sendable {
    enum Kind {
        case ignoreWhileRunning, cancelPrevious, waitForPrevious, runConcurrently
    }

    /// What the event does - a shared gate's own word for a handler passing through one.
    let kind: Kind

    /// The gate the handler shares; nil for one of its own.
    let gate: Gate?

    private init(kind: Kind, gate: Gate? = nil) {
        (self.kind, self.gate) = (kind, gate)
    }

    /// The event is let go while a run is under way - a save, an order, a sign-in.
    ///
    ///     Button("Save", policy: .ignoreWhileRunning) { try await model.save() }
    public static var ignoreWhileRunning: GatePolicy { GatePolicy(kind: .ignoreWhileRunning) }

    /// The run under way is cancelled and this one starts - a search, a movement to a new place.
    ///
    ///     TextField($query).onChanged(query, policy: .cancelPrevious) { results = try await search(query) }
    public static var cancelPrevious: GatePolicy { GatePolicy(kind: .cancelPrevious) }

    /// This one runs after the runs under way and waiting, in the order the events came.
    public static var waitForPrevious: GatePolicy { GatePolicy(kind: .waitForPrevious) }

    /// Nothing is held back: each event its own run beside the others - when runs do not touch each other's state.
    ///
    ///     TextField($query).onChanged(query, policy: .runConcurrently) { try await model.log(query) }
    public static var runConcurrently: GatePolicy { GatePolicy(kind: .runConcurrently) }

    /// The event passes through `gate`, which every handler and task written with it shares: it does as the gate's own
    /// policy says while a run of any of them is under way.
    ///
    ///     @State private var saving = Gate(.ignoreWhileRunning)
    ///
    ///     Button("Save", policy: .through(saving)) { try await model.save() }
    ///     Button("Save and close", policy: .through(saving)) { try await model.save(); close() }
    public static func through(_ gate: Gate) -> GatePolicy { GatePolicy(kind: gate.policy.kind, gate: gate) }

    /// What a step passes, which awaits nothing: no gate, so nothing holds it back.
    static var ungated: GatePolicy { runConcurrently }

    /// The same with no gate shared: what a gate itself does.
    var ownWord: GatePolicy { GatePolicy(kind: kind) }

    /// Two alike: what an event does, and the gate it shares.
    public static func == (one: GatePolicy, other: GatePolicy) -> Bool {
        one.kind == other.kind && one.gate === other.gate
    }

    /// Where a run `owner` starts goes: the shared gate's runs, or the owner's own.
    @MainActor
    func runs(for owner: RunOwner) -> GateRuns { gate?.runs ?? owner.ownRuns }
}
