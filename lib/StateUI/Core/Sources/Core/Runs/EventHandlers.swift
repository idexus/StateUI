// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What one event of one element runs - its handlers in written order - and each handler's runs, kept under the
/// event's id while the element handles it.
/// Design: docs/design/core/runs.md#the-runs-of-a-handler
@MainActor
final class EventHandlers {
    private(set) var handlers: [GatedHandler]
    /// The last value shown by a control whose value the tree computes. Nil for other events.
    var shown: MemberValue?
    private var owners: [RunOwner]

    init(_ handlers: [GatedHandler]) {
        self.handlers = handlers
        owners = handlers.map { _ in RunOwner() }
    }

    /// Takes the handlers a new render wrote; a handler no longer written has its runs superseded.
    func replace(_ written: [GatedHandler]) {
        keep(written.count)
        handlers = written
    }

    /// Keeps the runs of the first `count` handlers, each by its place: what a composed view's render writes of an
    /// event it starts itself, before the event hands the handlers their values. A handler no longer written has its
    /// runs superseded then, with no event to come.
    func keep(_ count: Int) {
        for owner in owners.dropFirst(count) { owner.orphan() }
        owners = Array(owners.prefix(count)) + (owners.count..<max(count, owners.count)).map { _ in RunOwner() }
        handlers = Array(handlers.prefix(count))
    }

    /// Starts every handler for an event carrying `payload`, each through its gate: the runs' tasks, each ended
    /// once its run has - at once where its gate let the event go.
    /// An event its element says changes nothing (`GatedHandler.admits`) starts none, and takes no gate.
    @discardableResult
    func start(payload: [MemberValue]?) -> [Task<Void, Never>] {
        // A silent choice can still have moved to another row with the same value.
        // Design: docs/design/views/bindings.md#two-way-controls
        if let shown, let value = payload?.first, value != shown {
            self.shown = value
            Renderer.shared.stateChanged(self)
        }
        guard handlers.allSatisfy({ $0.admits?(payload) ?? true }) else { return [] }
        return zip(handlers, owners).compactMap { handler, owner in
            guard handler.admits == nil else { return nil }
            return handler.policy.runs(for: owner).start(handler.run, handler.policy, payload: payload, owner: owner)
        }
    }

    /// How many handlers the event runs.
    var count: Int { handlers.count }

    /// The places the handlers stand at, each by the owner of its runs: the same for as long as as many are written.
    var places: [RunOwner] { owners }

    /// Starts the handler written at `index` alone, through its gate - what asks an event's handlers one after
    /// another; its run's task, nil for a place that runs nothing.
    func start(at index: Int, payload: [MemberValue]?) -> Task<Void, Never>? {
        guard handlers.indices.contains(index), handlers[index].admits == nil else { return nil }
        let (handler, owner) = (handlers[index], owners[index])
        return handler.policy.runs(for: owner).start(handler.run, handler.policy, payload: payload, owner: owner)
    }

    /// What starts `written` - a composed view's handlers, given the values of an event that came now - each
    /// through the owner kept at its place now, those `chosen` picks. Called after the frame, it starts nothing for a
    /// handler whose owner the registration no longer keeps by then: no longer written, or the view gone.
    /// Design: docs/design/core/runs.md#the-runs-of-a-handler
    func starting(_ written: [GatedHandler], chosen: @escaping (Int) -> Bool = { _ in true }) -> @MainActor () -> Void {
        let kept = Array(zip(written, owners).enumerated().filter { chosen($0.offset) }.map(\.element))
        return { [weak self] in
            for (handler, owner) in kept {
                guard let self, self.owners.contains(where: { $0 === owner }) else { continue }

                handler.policy.runs(for: owner).start(handler.run, handler.policy, payload: nil, owner: owner)
            }
        }
    }

    /// Starts `written` now - a composed view's handlers, given the values of an event - each through the owner
    /// kept at its place: the runs' tasks, each ended once its run has.
    func started(_ written: [GatedHandler]) -> [Task<Void, Never>] {
        zip(written, owners).map { handler, owner in
            handler.policy.runs(for: owner).start(handler.run, handler.policy, payload: nil, owner: owner)
        }
    }

    /// The element no longer handles the event: every run of it is superseded, and nothing it was told starts.
    func orphan() {
        for owner in owners { owner.orphan() }
        owners = []
        handlers = []
    }
}
