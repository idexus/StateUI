// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The targets the movements sent to one element hold, a property each: one object while the element stands.
/// A target stands over the property's description until the description says otherwise.
/// Design: docs/design/core/acts.md#a-movement-sent-to-a-property
@MainActor
final class LocalTargets {
    /// One property's target.
    struct Target {
        /// Where the property goes, or where it stands once there or stopped: what a complete message says.
        var value: PropValue

        /// The movement no message has carried yet.
        var waiting: Waiting?

        /// The newest movement a message carried, which the host walks and answers.
        var walked: Walked?

        /// The movements carried before it, each the host's to answer as the next reached the property.
        var passed: [Int: MotionRun] = [:]
    }

    /// A movement accepted and not yet in a message.
    struct Waiting {
        let run: MotionRun
        let completion: Int
        let law: Motion

        /// The target that stood before it, which a stop goes back to; nil where none did.
        let before: PropValue?
    }

    /// A movement a message carried.
    struct Walked {
        let run: MotionRun
        let completion: Int
        let law: Motion
    }

    /// What a message says of one property: its target, and the movement it is sent as.
    struct Carried {
        let property: Prop
        let value: PropValue
        let transition: HostTransition?
    }

    private(set) var held: [Prop: Target] = [:]

    /// The properties whose movement the next message stops.
    private var stopping: Set<Prop> = []

    /// Whether the element left: nothing of it is carried any more.
    private(set) var isDetached = false

    /// Whether a message has something of it to carry.
    var hasWork: Bool { !stopping.isEmpty || held.values.contains { $0.waiting != nil } }

    /// Takes a movement of `property` to `value` under `law`. One still waiting for its message ends superseded
    /// here; one a message carried is the host's to answer.
    func move(_ property: Prop, to value: PropValue, under law: Motion) -> MotionRun {
        var target = held[property] ?? Target(value: value)
        var before = held[property]?.value
        if let waiting = target.waiting {
            before = waiting.before
            Renderer.shared.unbook(waiting.completion)
            waiting.run.end(.superseded)
        }

        let run = MotionRun()
        let completion = Renderer.shared.book { [weak self] reply in
            run.land(reply)
            self?.answered(property, run, reply)
        }
        target.value = value
        target.waiting = Waiting(run: run, completion: completion, law: law, before: before)
        held[property] = target
        return run
    }

    /// Stops the movement of `property`: one still waiting ends stopped here, its target going back to the one
    /// before it; one the host walks is stopped by the next message, where it is shown.
    func stop(_ property: Prop) {
        guard var target = held[property] else { return }

        if let waiting = target.waiting {
            Renderer.shared.unbook(waiting.completion)
            waiting.run.end(.stopped)
            target.waiting = nil
            guard let before = waiting.before else {
                held[property] = nil
                return
            }
            target.value = before
        }
        held[property] = target
        if target.walked != nil { stopping.insert(property) }
    }

    /// The description of `property` says otherwise: its target stands no more. A movement still waiting ends
    /// superseded here; the host answers one it walks as the description reaches the property.
    func release(_ property: Prop) {
        guard let target = held.removeValue(forKey: property) else { return }

        stopping.remove(property)
        if let waiting = target.waiting {
            Renderer.shared.unbook(waiting.completion)
            waiting.run.end(.superseded)
        }
    }

    /// What the message being made carries: each waiting movement, the host's to answer from here on, and the
    /// properties to stop - in the properties' order.
    func take() -> (moved: [Carried], stopped: [Prop]) {
        var moved: [Carried] = []
        for property in held.keys.sorted() {
            guard var target = held[property], let waiting = target.waiting else { continue }

            if let walked = target.walked { target.passed[walked.completion] = walked.run }
            target.walked = Walked(run: waiting.run, completion: waiting.completion, law: waiting.law)
            target.waiting = nil
            held[property] = target
            moved.append(Carried(
                property: property, value: target.value,
                transition: HostTransition(motion: waiting.law, completion: waiting.completion)))
        }
        defer { stopping = [] }
        return (moved, stopping.sorted())
    }

    /// What a complete message says of the element: every target that stands, the movement the host walks
    /// sent with it again - a host that never heard of it starts it, one that walks it goes on. The movements
    /// passed before it end superseded here: a host made again answers none of them.
    func whole() -> [Carried] {
        held.keys.sorted().compactMap { property in
            guard var target = held[property] else { return nil }

            for id in target.passed.keys.sorted(by: >) {
                Renderer.shared.unbook(id)
                target.passed[id]?.end(.superseded)
            }
            target.passed = [:]
            held[property] = target
            return Carried(
                property: property, value: target.value,
                transition: target.walked.map { HostTransition(motion: $0.law, completion: $0.completion) })
        }
    }

    /// The host answered `run`: it is carried no more, and a property stopped with nothing after it stands
    /// where the host says it stopped.
    private func answered(_ property: Prop, _ run: MotionRun, _ reply: Reply) {
        guard var target = held[property] else { return }

        if target.walked?.run === run {
            target.walked = nil
            if run.outcome == .stopped, target.waiting == nil, case .finished(let values) = reply, values.count > 1 {
                target.value = values[1]
            }
        } else if let id = target.passed.first(where: { $0.value === run })?.key {
            target.passed[id] = nil
        }
        held[property] = target
    }

    /// The element left: every movement of it ends detached, once, and nothing of it is carried.
    func detach() {
        isDetached = true
        for property in held.keys.sorted() {
            guard let target = held[property] else { continue }

            let ended = [target.waiting.map { ($0.completion, $0.run) }, target.walked.map { ($0.completion, $0.run) }]
                .compactMap { $0 } + target.passed.sorted { $0.key > $1.key }.map { ($0.key, $0.value) }
            for (id, run) in ended {
                Renderer.shared.unbook(id)
                run.end(.detached)
            }
        }
        held = [:]
        stopping = []
    }
}
