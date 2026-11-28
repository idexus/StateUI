// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One registered engine and everything the board remembers about it: a value in
/// the board's book, its reasons to run read and written by the board alone.
/// Design: docs/design/core/cycle.md#the-board
@MainActor
struct EngineEntry {
    /// What the differ registered it under, which is also its tie-break.
    let id: Int

    /// Where it comes in the order, ascending; ties by `id` - the last render's.
    var priority: Double

    /// The arithmetic - rewritten by each render that describes the view, with that
    /// render's captures.
    var run: @MainActor (EngineCycle) -> EngineAnswer

    /// The states it follows, as the last render that described the view named them.
    private(set) var follows: [any EngineWatch]

    /// The stamps of everything it follows, as they stood when it last ran.
    private var seen: [ObjectIdentifier: Int] = [:]

    /// Whether a render described the view since it last ran.
    var armed = true

    /// Whether its own last answer was `.again`.
    var awake = false

    /// Whether it is a state's animator: animators run first, on the frame before, and are published together.
    /// Design: docs/design/core/cycle.md#engine-order
    var animates = false

    /// When it last ran, on the board's own clock.
    var lastRan: Double = 0

    /// The cycle its last run was of, by the board's count; nil until it has run.
    var ranOnFrame: UInt64?

    init(
        id: Int,
        priority: Double,
        follows: [any EngineWatch],
        run: @escaping @MainActor (EngineCycle) -> EngineAnswer
    ) {

        self.id = id
        self.priority = priority
        self.follows = follows
        self.run = run
    }

    /// Takes the states a render named, forgetting every stamp where they differ from
    /// those followed.
    /// Design: docs/design/core/cycle.md#what-wakes-an-engine
    mutating func follow(_ named: [any EngineWatch]) {
        guard named.count != follows.count
            || zip(named, follows).contains(where: { $0 !== $1 })
        else { return }

        follows = named
        seen.removeAll()
    }

    /// Whether it has a reason to run: a render armed it, its last answer was
    /// `.again`, or anything it follows has been written since it last ran.
    var due: Bool {
        armed || awake || stirred
    }

    /// Whether it was armed or a state it follows was written since it last ran: a reason a turn answers at once,
    /// where one going on of its own waits for the display's frame.
    var asked: Bool {
        armed || stirred
    }

    /// Whether a state it follows was written since it last ran.
    private var stirred: Bool {
        follows.contains { seen[ObjectIdentifier($0)] != $0.stamp }
    }

    /// Notes where everything it follows stands with no run: what stirred an engine going on of its own in a
    /// frame's settling round is read on the frame it has coming.
    /// Design: docs/design/core/cycle.md#a-frame-settles
    mutating func noticed() {
        for storage in follows {
            seen[ObjectIdentifier(storage)] = storage.stamp
        }
    }

    /// Notes where the watches stand, of those it follows and had seen as they stood `before`: the host's
    /// answer to its own write. One it had not seen keeps its reason.
    mutating func noticed(_ before: [(watch: any EngineWatch, stamp: Int)]) {
        for (watch, stamp) in before where seen[ObjectIdentifier(watch)] == stamp {
            if follows.contains(where: { $0 === watch }) { seen[ObjectIdentifier(watch)] = watch.stamp }
        }
    }

    /// It was put off for an answer still to come: asked for again, with the clock and the answer it had.
    mutating func putOff() {
        armed = true
    }

    /// Notes that it ran at `now` and what it answered, and where everything it
    /// follows stands - after the run, so its own writes are no reason to run again.
    mutating func ran(at now: Double, frame: UInt64, answering answer: EngineAnswer) {
        for storage in follows {
            seen[ObjectIdentifier(storage)] = storage.stamp
        }

        lastRan = now
        ranOnFrame = frame
        armed = false
        awake = answer == .again
    }
}

// MARK: - Attaching one
