// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/channels.md#who-animates-it
/// How the core performs what a binding's channel is commanded: a movement sent, a stop. It owns nothing and
/// starts nothing; nothing public reaches it.
@MainActor
extension Binding where Value: ChannelValue {
    /// Sends the value there under `motion`, or its law where none is given - a binding's channel's movement, which
    /// has admitted the command and found the channel standing. An engine's state takes no motion, and is put
    /// there at once under `.none`. `axis` is the one number moved, where the movement is an axis's: it alone is
    /// weighed for its law, and sent where it is going already, it alone begins again.
    /// Design: docs/design/core/channels.md#moving-and-waiting
    func send(
        to target: Value, under law: MotionLaw?, axis: Int? = nil
    ) -> MotionRun {
        // Reached once: a model's field is caught up with its model each time it is reached, and between the
        // destination laid and the model told that would put the field back where the model still stands.
        // Design: docs/design/core/channels.md#moving-and-waiting
        let storage = storage

        // An engine's state takes no motion: refused before anything is written. Through a channel `.none` is
        // no motion but a place to be put at, and a state nothing animates takes no movement at all.
        // Design: docs/design/core/channels.md#a-bindings-channel
        let engineAnimates = storage.engineAnimates
        let put = engineAnimates && law?.kind == MotionLaw.Kind.none
        if engineAnimates, law != nil, !put { return MotionRun(ended: .notStarted(.incompatibleAnimator)) }

        // The laws views declare for it disagree: only a movement that does not animate goes through.
        let standing = storage.channelLanes?.destination ?? wrappedValue
        let moved = axis.map { [$0] } ?? State<Value>.Storage.lanes(changedFrom: standing, to: target)
        let ruled = storage.travelling(moved)
        if !ruled.landing.isEmpty, law?.kind != MotionLaw.Kind.none {
            return MotionRun(ended: .notStarted(.conflictingDeclarations))
        }

        // A destination the state refuses is no movement.
        guard storage.admits(target) else { return MotionRun(ended: .notStarted(.invalidDestination)) }

        // The channel stands, or the command found none: nothing is written, the way back included.
        guard let image = storage.shownChannel, storage.channelLanes != nil else {
            return MotionRun(ended: .notStarted(.noConsumer))
        }

        // A derived state goes back to its sources first, whole or not at all: then its own channel travels.
        // Design: docs/design/core/channels.md#the-way-back
        if let conversion = storage.conversion {
            switch conversion.writeBack(target, origin: .program) {
            case .landed:
                break
            case .readOnly:
                return MotionRun(ended: .notStarted(.readOnlyConversion))
            case .refused(let why):
                complain(why)
                return MotionRun(ended: .notStarted(.invalidDestination))
            }
        }

        // Read once the way back has run: what it wrote may have moved where the state is going.
        guard let lanes = storage.channelLanes else { return MotionRun(ended: .notStarted(.noConsumer)) }

        if put { return storage.put(target) }
        if engineAnimates { return storage.handToTheEngine(target) }

        // The movement is a crossing of its own: what was written before it, and what is written after, reach
        // the host apart from its lanes, its motion and its waiter.
        // Design: docs/design/core/cycle.md#a-commands-own-crossing
        let board = Renderer.shared.board
        board.seal(image)
        defer { board.seal(image) }

        let run = MotionRun()
        var traveling = lanes
        let waiter = Renderer.shared.book { run.land($0) }

        image.waiters = image.waiters.filter { Renderer.shared.completions[$0] != nil } + [waiter]
        traveling.destination = target
        traveling.completion = Double(waiter)

        // A motion given is this move's alone; without one the value travels under the law declared for it,
        // else its own.
        traveling.law = law ?? ruled.law

        // The waiter forces the destination only where no lane of it changes - a fresh movement even to where it is
        // going; otherwise the lanes it changes are the movement, and the others travel on.
        // Design: docs/design/core/channels.md#moving-and-waiting
        let whole = axis.map { CarriedImage.bit(of: Value.lanes + $0) } ?? ChannelLanes<Value>.mask(of: .destination)
        let fresh = lanes.destination == target ? whole : 0
        storage.lay(
            [.destination, .completion, .law], of: traveling,
            forcing: fresh | ChannelLanes<Value>.mask(of: .completion))

        storage.moved(to: target)
        return run
    }

    /// Stops the movement of `lanes` - of every number where none is named - where the host last showed them:
    /// the state takes that value first, as the program's, so one it refuses, or a derived state with no way
    /// back, throws and the movement goes on. Numbers at rest are left alone, and nothing is written for them.
    /// Design: docs/design/core/channels.md#stopping
    func halt(_ lanes: [Int]? = nil) throws {
        // Reached once, as a movement's is.
        let storage = storage
        guard HandlerRun.admits("a stop"), let image = storage.shownChannel, let standing = storage.channelLanes
        else { return }
        guard case .lanes(var numbers) = standing.carried(in: .current) else { return }

        let width = Value.lanes
        let moving = (lanes ?? Array(0..<width)).filter {
            numbers[$0] != numbers[width + $0] || numbers[width * 2 + $0] != 0
        }
        let name = storage.authorName ?? "a state"
        // An engine's movement is the engine's to stop, and one movement: the host animates nothing of it, and a
        // number of it that moves stops it whole. A number at rest stops nothing; the whole state at rest writes
        // nothing - a movement the engine left open there hears `.stopped` and the engine idles.
        guard !storage.engineAnimates else {
            guard !moving.isEmpty else { return lanes == nil ? storage.stopTheEngineAtRest() : () }
            guard storage.admits(standing.value) else {
                throw StateUIError.notPerformed(act: "stop", reason: "`\(name)` refuses the value it stands at")
            }
            return storage.stopTheEngine()
        }
        guard !moving.isEmpty else { return }

        for lane in moving {
            numbers[width + lane] = numbers[lane]
            numbers[width * 2 + lane] = 0
        }
        numbers[ChannelLanes<Value>.range(of: .stopped).lowerBound] += 1
        guard let stopping = ChannelLanes<Value>(carried: .lanes(numbers)) else { return }

        guard storage.admits(stopping.destination) else {
            throw StateUIError.notPerformed(act: "stop", reason: "`\(name)` refuses the value it stands at")
        }
        if let conversion = storage.conversion {
            switch conversion.writeBack(stopping.destination, origin: .program) {
            case .landed: break
            case .readOnly:
                throw StateUIError.notPerformed(act: "stop", reason: "`\(name)` is derived with no way back")
            case .refused(let why):
                throw StateUIError.notPerformed(act: "stop", reason: why)
            }
        }

        // What was written before a stop crosses before it: a write is heard, and then the stop.
        Renderer.shared.board.seal(image)

        // The lanes named are the ones that stop: the host puts them where the state took them.
        let named = moving.reduce(into: ChannelLanes<Value>.mask(of: .stopped)) { mask, lane in
            mask |= CarriedImage.bit(of: lane) | CarriedImage.bit(of: width + lane)
                | CarriedImage.bit(of: width * 2 + lane)
        }
        storage.lay([.value, .destination, .velocity, .stopped], of: stopping, forcing: named)
        storage.moved(to: stopping.destination)
        storage.stoppedWhereItStands()

        // A model may take another value than it was handed: the movement ends on what it holds.
        guard case .lanes(var held)? = storage.channelLanes?.carried(in: .current),
              moving.contains(where: { held[width + $0] != numbers[width + $0] })
        else { return }

        for lane in moving {
            held[lane] = held[width + lane]
            held[width * 2 + lane] = 0
        }
        if let landing = ChannelLanes<Value>(carried: .lanes(held)) {
            storage.lay([.value, .velocity], of: landing, forcing: named)
        }
    }
}
