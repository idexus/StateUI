// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The runs under way through one gate: what an event that comes while one is under way does, by the gate's policy.
/// Design: docs/design/core/runs.md#a-gate
@MainActor
final class GateRuns {
    /// One run the slot took: under way, or waiting for its turn while `turn` is set.
    @MainActor private final class Entry {
        let run = HandlerRun()
        let owner: ObjectIdentifier
        var task: Task<Void, Never>?
        var teardown: HostTeardown?
        var turn: CheckedContinuation<Bool, Never>?

        init(owner: ObjectIdentifier) { self.owner = owner }
    }

    private var entries: [Entry] = []

    /// The runs of every slot under way or waiting: each one's origin, by its number.
    private static var standing: [Int: Int] = [:]

    /// How many runs of every slot are under way or wait: the tally's `runs`.
    static var underWay: Int { standing.count }

    /// How many runs under way or waiting descend from a run begun after `mark` - a count `HandlerRun.begun` gave:
    /// what a test waits on after an act, what a run begun before the mark began left out.
    static func underWay(since mark: Int) -> Int {
        standing.values.count { $0 > mark }
    }

    /// Told whether a run is under way or waits, as that changes.
    var busyChanged: ((Bool) -> Void)?

    private var busy = false {
        didSet { if busy != oldValue { busyChanged?(busy) } }
    }

    /// Starts `handler` for `owner` as `policy` says, given the runs under way: the run's task, ended at once where
    /// the policy lets it go.
    @discardableResult
    func start(
        _ handler: @escaping EventHandler, _ policy: GatePolicy, payload: [MemberValue]?, owner: RunOwner
    ) -> Task<Void, Never> {
        guard owner.isCurrent else { return Task.immediate {} }
        owner.started(in: self)
        let entry = Entry(owner: ObjectIdentifier(owner))
        let run = entry.run

        // Begun wherever its event was raised - inside an engine's run, a layout's arithmetic - it is a handler's.
        // Design: docs/design/core/channels.md#a-bindings-channel
        let task = FrameArithmetic.outside {
            Task.immediate { @MainActor in
                guard await self.admit(entry, policy) else { return }

                if Task.isCancelled {
                    run.supersede()
                } else {
                    await HandlerRun.$current.withValue(run) {
                        if let payload { EventBuffer.current = payload }

                        do {
                            try await withTaskCancellationHandler {
                                try await handler()
                            } onCancel: {
                                run.supersede()
                            }
                        } catch is CancellationError where run.superseded {
                            // A superseded run ends here, as asked.
                        } catch {
                            Renderer.shared.report(error)
                        }
                    }
                }

                self.finished(entry)
            }
        }

        entry.task = task
        HostTeardown.record(task)
        entry.teardown?.follow(task)
        entry.teardown = nil
        // Superseded in its first step, before the task was in hand: cancelled as it comes to hand.
        if run.superseded { task.cancel() }
        return task
    }

    /// `owner`'s runs are superseded and its waiting ones end unrun; the other owners' stand.
    func orphan(_ owner: RunOwner) {
        let leaving = ObjectIdentifier(owner)
        for entry in entries where entry.owner == leaving {
            if let task = entry.task {
                HostTeardown.record(task)
            } else if entry.teardown == nil, let ending = HostTeardown.current, ending.reserve() {
                entry.teardown = ending
            }
        }
        supersede { $0 == leaving }
        dropWaiting { $0.owner == leaving }
    }

    /// Whether `entry` runs, as `policy` says given the runs under way: let go, after the others, or now.
    private func admit(_ entry: Entry, _ policy: GatePolicy) async -> Bool {
        if !entries.isEmpty {
            switch policy.kind {
            case .ignoreWhileRunning:
                return false
            case .cancelPrevious:
                supersede { _ in true }
            case .waitForPrevious:
                let run = entry.run
                return await withTaskCancellationHandler {
                    await withCheckedContinuation { turn in
                        entry.turn = turn
                        take(entry)
                    }
                } onCancel: {
                    libraryTask { self.dropWaiting { $0.run === run } }
                }
            case .runConcurrently:
                break
            }
        }

        take(entry)
        return true
    }

    private func take(_ entry: Entry) {
        entries.append(entry)
        GateRuns.standing[entry.run.number] = entry.run.origin
        busy = true
    }

    /// The waiting runs `chosen` picks leave the queue unrun, their tasks ending.
    private func dropWaiting(where chosen: (Entry) -> Bool) {
        let dropped = entries.filter { $0.turn != nil && chosen($0) }
        entries.removeAll { entry in dropped.contains { $0 === entry } }
        for entry in dropped { GateRuns.standing.removeValue(forKey: entry.run.number) }
        for entry in dropped {
            let turn = entry.turn
            entry.turn = nil
            turn?.resume(returning: false)
        }
        busy = !entries.isEmpty
    }

    private func supersede(where chosen: (ObjectIdentifier) -> Bool) {
        for entry in entries where entry.turn == nil && chosen(entry.owner) && !entry.run.superseded {
            entry.run.supersede()
            entry.task?.cancel()
        }
    }

    private func finished(_ entry: Entry) {
        entries.removeAll { $0 === entry }
        GateRuns.standing.removeValue(forKey: entry.run.number)

        if !entries.contains(where: { $0.turn == nil }), let next = entries.first {
            let turn = next.turn
            next.turn = nil
            turn?.resume(returning: true)
        }
        busy = !entries.isEmpty
    }
}

/// Who started a run: a handler of an element's event, what an element's walk found to run, a host event's
/// subscription, a shared gate's tasks, or a control the library composes. An element leaving supersedes its owners'
/// runs - in a gate others pass through too, its own alone.
/// Design: docs/design/core/runs.md#a-gate
@MainActor
final class RunOwner {
    private var startedIn: [GateRuns] = []

    private(set) var isCurrent = true

    /// The runs of a handler whose gate is a policy alone, each handler its own.
    private(set) lazy var ownRuns = GateRuns()
    private var quiet: GateRuns?

    /// A pending change belongs to this watch alone. Only its last event reaches a shared gate.
    func start(_ found: FoundHandler) {
        let runs = found.policy.runs(for: self)
        guard found.debounce > .zero else {
            quiet?.orphan(self)
            runs.start(found.run, found.policy, payload: nil, owner: self)
            return
        }
        if found.policy.kind == .cancelPrevious { runs.orphan(self) }
        let waiting = quiet ?? GateRuns()
        quiet = waiting
        waiting.start({
            if let sleep = WindowDiagnostics.current?.debounce {
                try await sleep(found.debounce)
            } else {
                try await Task.sleep(for: found.debounce)
            }
            try Task.checkCancellation()
            runs.start(found.run, found.policy, payload: nil, owner: self)
        }, .cancelPrevious, payload: nil, owner: self)
    }

    /// A run of this owner started in `gateRuns`.
    func started(in gateRuns: GateRuns) {
        if !startedIn.contains(where: { $0 === gateRuns }) { startedIn.append(gateRuns) }
    }

    /// Every run this owner started is superseded, gate by gate in the order it first started one there.
    func orphan() {
        guard isCurrent else { return }
        isCurrent = false
        for gateRuns in startedIn { gateRuns.orphan(self) }
        startedIn.removeAll()
    }
}
