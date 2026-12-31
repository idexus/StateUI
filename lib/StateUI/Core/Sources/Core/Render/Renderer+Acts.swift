// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

// The act queue: the acts the application sends, and the completions waiting
// for an answer.
// Design: docs/design/core/acts.md#completion-ids

extension Renderer {
    /// Registers a waiter for an animation's end and answers the id written on its
    /// image - the counter every awaited act draws from.
    /// Design: docs/design/core/channels.md#moving-and-waiting
    func book(_ completion: @escaping (Reply) -> Void) -> Int {
        let issued = nextCompletionId

        completions[issued] = completion
        nextCompletionId -= 1

        return issued
    }

    /// Books a presentation change at the view standing at `place`: its two waiters, and the record the
    /// next render carries, `runs` the element's it is made at. It asks for that render - a write no view reads, or one a host
    /// carries, asks for none.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    func change(at place: [ElementID], of runs: ElementRuns? = nil, writing states: [Int32: UInt64] = [:]) -> PresentationChange {
        let change = PresentationChange()
        let applied = book { change.land(applied: $0) }
        let settled = book { change.land(settled: $0) }
        changeWaiters.formUnion([applied, settled])
        let sent = states.sorted { $0.key < $1.key }.map { HostSentState(state: $0.key, lanes: $0.value) }
        changes.append(HostPresentationChange(place: place, states: sent, applied: applied, settled: settled))
        changesMadeAt[settled] = runs
        setNeedsTurn()
        return change
    }

    /// The lanes `lanes` of the state `number` were sent somewhere, the changes booked before yet to reach their host. Sent
    /// by the render that carries them, as a property it moves is, they are every change's, by a run to come; sent by
    /// anything else, a change loses those it sent - the movement that comes is another's.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    func changesHear(_ lanes: UInt64, of number: Int32) {
        for each in changes.indices {
            let at = changes[each].states.firstIndex { $0.state >= number } ?? changes[each].states.endIndex
            let known = changes[each].states.indices.contains(at) && changes[each].states[at].state == number
            if renderSends {
                if !known { changes[each].states.insert(HostSentState(state: number, lanes: 0), at: at) }
                changes[each].states[at].lanes |= lanes
            } else if known, changes[each].states[at].lanes & lanes != 0 {
                changes[each].sentOn.append(HostSentState(state: number, lanes: changes[each].states[at].lanes & lanes))
                changes[each].states[at].lanes &= ~lanes
                if changes[each].states[at].lanes == 0 { changes[each].states.remove(at: at) }
            }
        }
    }

    /// The changes booked `from` there on, by the handlers of a render: whether `patch`, the render's, describes each one's view
    /// whole, a view the host may not have before it.
    func changesFindTheirViews(from first: Int, in patch: HostPatch) {
        for each in changes.indices.dropFirst(first) {
            let place = changes[each].place
            let view = place.dropFirst().reduce(place.first == patch.id ? patch : nil) { above, key in
                above?.children.first { $0.id == key }
            }
            changes[each].comesWithItsView = view?.fresh == true
        }
    }

    /// The element rendered at `place`, the keys from the root down; nil where none stands so.
    private func element(at place: [ElementID]) -> RenderedNode? {
        place.dropFirst().reduce(rendered?.id == place.first ? rendered : nil) { above, key in
            above?.children.first { $0.id == key }
        }
    }

    /// Takes the changes booked since the last take, for the render that carries them.
    func takeChanges() -> [HostPresentationChange] {
        sendWhatTheBuildConverts()
        defer {
            changes.removeAll()
            changesMadeAt.removeAll()
        }
        // One made at a view this render describes stands at that view, not at another a later walk of it put in its place.
        for each in changes.indices where changes[each].comesWithItsView {
            if element(at: changes[each].place)?.runs !== changesMadeAt[changes[each].settled] { changes[each].place = [] }
        }
        // What the host has yet to read crosses in the cycle after this render: sent by its build, or by a handler it ran.
        for each in changes.indices {
            for at in changes[each].states.indices {
                let state = changes[each].states[at]
                guard let image = storage(of: state.state) else { continue }
                changes[each].states[at].crossings = image.crossings(of: state.lanes)
            }
        }
        return changes
    }

    /// A conversion a render that carries changes built anew sends its state where its new arithmetic puts it.
    func sendWhatTheBuildConverts() {
        guard !changes.isEmpty else { return }

        renderSends = true
        board.conversions.settle()
        renderSends = false
    }

    /// The application ends: no host shows its changes, nor answers them. Each waiter hears so, the earliest first.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    func endChanges() {
        changes.removeAll()
        changesMadeAt.removeAll()
        for waiter in changeWaiters.sorted(by: >) {
            HostBoundary.fail(waiter, reason: "the application's host is closing")
        }
    }

    /// The completions nobody has answered yet - what a test playing the host answers.
    var waiting: [Int] { Array(completions.keys) }

    /// Queues an act by its token, the library's or an application's: the id its answer comes under, where a
    /// caller waits for one.
    @discardableResult
    func send(
        _ act: ActKey, _ arguments: [MemberValue], seen: Int32? = nil, completion: ((Reply) -> Void)?
    ) -> Int? {
        enqueue({ HostActCall(act: act, arguments: arguments, completion: $0, seen: seen) }, completion)
    }

    /// Queues a library act nobody waits on, its arguments as its member declares.
    func send<Owner: Contract, each Argument: HostRepresentable, Answer>(
        _ act: ElementAct<Owner, (repeat each Argument), Answer>,
        _ arguments: repeat each Argument
    ) {
        send(act.token, MemberValues.encode(repeat each arguments), completion: nil)
    }

    /// Queues an act: the id its answer comes under, where a caller waits for one.
    @discardableResult
    private func enqueue(_ make: (Int?) -> HostActCall, _ completion: ((Reply) -> Void)?) -> Int? {
        guard HandlerRun.admits("an act") else { return nil }
        // A conversion's arithmetic asks the host for nothing: it may be worked out again at any time.
        guard !ConversionScope.running else {
            let reason = "a conversion's arithmetic sends no act"
            if let completion { completion(.failed(reason)) }
            else { complain("\(make(nil).name) was not performed: \(reason)") }
            return nil
        }
        guard HostTeardown.current == nil else {
            let reason = "the application's host is closing"
            if let completion { completion(.failed(reason)) }
            else { complain("\(make(nil).name) was not performed: \(reason)") }
            return nil
        }

        var id: Int?

        if let completion = completion {
            id = nextCompletionId
            completions[nextCompletionId] = completion
            nextCompletionId -= 1
        }

        actCalls.append(make(id))

        // An act sent where no turn follows - an application's own callback - would wait for the next event.
        UIThreadExecutor.shared.askForTurn()
        return id
    }

    /// Acts queued and not yet taken, waiting saves included - work for a turn.
    var actCallsPending: Int {
        // A save waiting is an act the moment it is taken (PersistentStore.swift).
        actCalls.count + PersistentStore.shared.pending
            + OpenScenes.shared.pendingSaves
    }

    /// Queues an act and suspends until the host answers, running and resuming on
    /// the UI thread. Throws `StateUIError.notPerformed` with the host's reason.
    /// Design: docs/design/core/acts.md#awaiting-an-answer
    func call(
        _ act: ActKey,
        _ arguments: [MemberValue] = [],
        seen: Int32? = nil
    ) async throws -> [MemberValue] {
        try await answered(act.name) { self.send(act, arguments, seen: seen, completion: $0) }
    }

    /// The suspension itself: queues through `send`, waits for the reply, and
    /// turns its arms into a return and a throw. A caller whose task is cancelled - its run superseded, its element
    /// gone - stops waiting at once, and the host stops the call (`abandon`).
    /// Design: docs/design/core/acts.md#a-call-ends-with-its-run
    func answered(
        _ act: String,
        _ send: (@escaping (Reply) -> Void) -> Int?
    ) async throws -> [MemberValue] {
        // A superseded run's act never leaves: it fails as the run's cancellation.
        guard HandlerRun.admits("an act") else { throw CancellationError() }
        guard HostTeardown.current == nil else {
            throw StateUIError.notPerformed(act: act, reason: "the application's host is closing")
        }

        let call = WaitingCall()
        let reply = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Reply, Never>) in
                let id = send { outcome in
                    // Counted here and lowered first thing after the resume, so a host can tell a
                    // resume still landing from nothing to wait for.
                    Renderer.shared.resumesPending += 1
                    continuation.resume(returning: outcome)
                }
                call.id.withLock { $0 = id }
            }
        } onCancel: {
            libraryTask { Renderer.shared.abandon(call.id.withLock { $0 }) }
        }

        resumesPending -= 1

        switch reply {
        case .finished(let values):
            return values
        case .failed(let message):
            throw StateUIError.notPerformed(act: act, reason: message)
        case .cancelled:
            throw CancellationError()
        }
    }

    /// The caller waiting under `id` went with its run: it hears its cancellation now, an answer coming later counts
    /// for nothing, and the host stops what it performs for it (`ApplicationContract.cancelCall`).
    /// Design: docs/design/core/acts.md#a-call-ends-with-its-run
    func abandon(_ id: Int?) {
        guard let id, let completion = completions.removeValue(forKey: id) else { return }
        completion(.cancelled)
        actCalls.append(HostActCall(ApplicationContract.cancelCall, id))
        UIThreadExecutor.shared.askForTurn()
    }

    /// Reports a handler that threw, as an ordinary act - a complaint as its application's tree ends - and keeps
    /// what it said with the run it threw in, for a test's window. A cancellation ends its run quietly, superseded or
    /// not: an awaited act something later took over is no failure of the author's.
    /// Design: docs/design/core/acts.md#a-call-ends-with-its-run
    func report(_ error: Error) {
        guard !(error is CancellationError) else { return }
        let reason = String(describing: error)
        WindowDiagnostics.current?.failed(reason, origin: HandlerRun.current?.origin)
        handlerFailures.heard(reason, from: HandlerRun.current?.origin)
        let testing = WindowDiagnostics.current != nil
        if testing || HostTeardown.current != nil {
            complain(reason, code: testing ? .handlerFailed : nil)
        }
        guard HostTeardown.current == nil else { return }
        send(ApplicationContract.handlerFailed, reason)
    }

    /// Hands the queued acts over typed; a Swift host answers each by its id.
    func takeActCalls() -> [HostActCall] {
        // Saves become acts here, one per key per take with the last value.
        // Design: docs/design/core/state.md#kept-state
        let saves = PersistentStore.shared.takeWaiting().map {
            HostActCall(ApplicationContract.persistValue, Name($0.name), $0.value)
        }

        let queued = actCalls
        actCalls.removeAll(keepingCapacity: true)

        // And what the open scenes keep, the same way (OpenScenes.swift).
        return queued + saves + OpenScenes.shared.takeSaves()
    }
}

/// The id a waiting caller's answer comes under: written as the call is queued and read as its run is cancelled.
private final class WaitingCall: Sendable {
    let id = Mutex<Int?>(nil)
}
