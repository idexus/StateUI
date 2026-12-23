// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// What an id the host reports runs: a handler, or a continuation waiting.
// Design: docs/design/core/render.md#starting-a-handler

extension Renderer {
    /// Runs what an id refers to - an element's handlers, or a waiting continuation when negative; false if unknown.
    func dispatch(_ handlerId: Int, ended: (@MainActor () -> Void)? = nil) -> Bool {
        if handlerId < 0 {
            // Removed before it runs: what it resumes may book or answer another.
            let taken = completions.removeValue(forKey: handlerId)
            changeWaiters.remove(handlerId)

            guard let completion = taken else { return false }
            completion(ReplyBuffer.current)

            // Nothing runs here: the job a resume produces does not exist yet.
            return true
        }

        // The differ holds these: a carried element still answers for its buttons.
        guard let registration = differ.handler(handlerId) else { return false }

        differ.heard(handlerId)
        start(registration, ended: ended)
        return true
    }

    /// Starts a dispatched event's handlers and says `ended` once every run it started has: one that awaits when
    /// it does, one its gate let go at once.
    /// Design: docs/design/core/runs.md#an-event-that-says-when-its-runs-ended
    func start(_ handlers: EventHandlers, ended: (@MainActor () -> Void)?) {
        let runs = start(handlers)
        guard let ended else { return }

        Task { @MainActor in
            for run in runs { await run.value }
            ended()
        }
    }

    /// Starts a dispatched event's handlers, each through its gate - the road a test exercises too - outside
    /// every run: whatever task the host reported it from, its runs descend from none.
    /// Design: docs/design/core/runs.md#the-runs-of-a-handler
    @discardableResult
    func start(_ handlers: EventHandlers) -> [Task<Void, Never>] {
        // Read now: a handler that suspends keeps the payload it started with.
        let payload = EventBuffer.current
        return HostTeardown.$current.withValue(nil) {
            HandlerRun.$current.withValue(nil) { handlers.start(payload: payload) }
        }
    }

    /// Starts one of an event's handlers alone, the one written at `index`, as `start(_:)` starts them all:
    /// outside every run, with the payload the buffer holds.
    func start(_ handlers: EventHandlers, at index: Int) -> Task<Void, Never>? {
        let payload = EventBuffer.current
        return HostTeardown.$current.withValue(nil) {
            HandlerRun.$current.withValue(nil) { handlers.start(at: index, payload: payload) }
        }
    }

    /// Runs a handler a render's walk found, with no payload, through its gate, outside every run, as an event's.
    /// Design: docs/design/core/runs.md#what-a-walk-runs
    func run(_ found: FoundHandler, teardown: HostTeardown? = nil) {
        guard found.owner?.isCurrent != false else { return }
        HostTeardown.$current.withValue(teardown) {
            HandlerRun.$current.withValue(nil) {
                if let owner = found.owner {
                    found.policy.runs(for: owner).start(found.run, found.policy, payload: nil, owner: owner)
                } else {
                    begin(found.run, payload: nil)
                }
            }
        }
    }

    /// Runs a handler on `MainActor` here and now, up to its first suspension.
    /// Design: docs/design/core/render.md#starting-a-handler
    private func begin(_ handler: @escaping EventHandler, payload: [MemberValue]?) {
        let task = FrameArithmetic.outside {
            Task.immediate { @MainActor in
                if let payload {
                    EventBuffer.current = payload
                }

                do {
                    try await handler()
                } catch {
                    Renderer.shared.report(error)
                }
            }
        }
        HostTeardown.record(task)
    }

    /// Starts what a render found with no settle pass left, in a later turn of `MainActor`.
    func queue(_ found: FoundHandler) {
        libraryTask {
            Renderer.shared.run(found)
        }
    }
}

/// The payload of the event being dispatched, in the event's declared order.
/// Design: docs/design/core/render.md#the-event-and-reply-buffers
@MainActor
enum EventBuffer {
    // Written and read during one dispatch, on the UI thread.
    static var current: [MemberValue] = []
}

/// The outcome of the act being answered, read by the continuation it resumes.
@MainActor
enum ReplyBuffer {
    // Written and read during one dispatch, on the UI thread.
    static var current: Reply = .finished([])
}
