// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The cycle: every write since the last one latched, the engines run over one
// picture, and what moved published - once per frame, in that order.
// Design: docs/design/core/cycle.md#the-board

/// The display cycle's images, engines and cycle.
/// Design: docs/design/core/cycle.md#the-board
@MainActor
final class CycleBoard {
    /// Every image of this board, weakly: a state belongs to its view.
    private var images: [WeakImage] = []

    /// The engines in running order: ascending priority, then registration.
    private var engines: [EngineEntry] = []

    /// The conversions live elements wear, kept up to date from their sources' destinations.
    /// Design: docs/design/core/channels.md#the-graph-of-destinations
    let conversions = ConversionGraph()

    /// The movements engines finished this cycle, for the host to answer once it has shown the frame.
    /// Design: docs/design/core/channels.md#an-engine-that-animates
    var finished: [HostFinishedMotion] = []

    /// The layouts whose program was worked out this cycle, for the host to read once the cycle is over.
    /// Design: docs/design/core/layout-program.md#what-runs-it-again
    var stirred: [UInt64] = []

    /// The samples the animators offered this cycle, published together once they have all run.
    private var offered: [() -> Void] = []

    /// Offers a sample an animator made, published with the others of its cycle.
    func offer(_ publish: @escaping () -> Void) {
        if cycling { offered.append(publish) } else { publish() }
    }

    /// The readings booked for the end of their window, known weakly, in the order booked.
    /// Design: docs/design/core/channels.md#readings
    private var readings: [WeakReadingBooking] = []

    /// Books `sampling` for the first frame shown at or past the end of its window; `wake` says when that is.
    func book(_ booking: ReadingBooking) {
        readings.append(WeakReadingBooking(booking))
    }

    /// What changed since a frame was last shown - a state's sample, what a view shows of a property: the readings
    /// of each are taken once this one is.
    private var sampled: [any AnyShownReading] = []

    /// `source`'s sample changed: its readings wait for the frame that shows it.
    func sampled(_ source: any AnyShownReading) {
        if !sampled.contains(where: { $0 === source }) { sampled.append(source) }
    }

    /// Whether a sample changed whose readings wait for the frame to be shown - whoever told of it, a host's
    /// channel or an engine of the application in the cycle itself.
    var readingsWait: Bool { !sampled.isEmpty }

    /// The host has shown the frame at `now`: the readings of what it shows are taken - of every sample that
    /// changed, and those booked whose window has ended. Answers the earliest time a reading still waits for.
    /// Design: docs/design/core/channels.md#readings
    func applied(at now: Double) -> Double? {
        frame(at: now)
        let changed = sampled
        sampled = []
        for source in changed { source.sampleTaken(at: now) }
        readings.removeAll { $0.booking?.takeBooked(at: now) ?? true }
        return readings.compactMap { $0.booking?.booked }.min()
    }

    /// Whether a cycle is between its latch and its publish - which decides where a
    /// write lands and what a read answers.
    /// Design: docs/design/core/cycle.md#three-copies-of-a-value
    private var cycling = false

    /// When the last cycle ran, on the clock the host hands in.
    private var last: Double = 0

    /// How many cycles have run.
    private var count: UInt64 = 0

    /// The time of the display's latest frame this side heard of - a report's or a cycle's - which every sample
    /// read until the next one shares.
    /// Design: docs/design/core/channels.md#the-sample
    private(set) var frameTime: Double = 0

    /// The display's frame at `time` has begun; time never goes back. What the host says while a cycle runs is
    /// of that cycle's instant; a later frame forgets which engine wrote what on the one before, so the frames
    /// of a movement an engine began - its landing on the very next - are that engine's to hear.
    /// Design: docs/design/core/cycle.md#what-wakes-an-engine
    func frame(at time: Double) {
        guard !cycling, time > frameTime else { return }

        frameTime = time
        for held in images { held.image?.writers = [:] }
    }

    /// An image's working copy, what of it waits to be published and its counts, as they stand.
    struct Held {
        let working: [UInt8]
        let pending: [UInt8]?
        let pendingMask: UInt64
        let dirty: UInt64
        let stamp: Int
        let targetRevision: Int
        let awaited: UInt64
        let writers: [Int: UInt64]
    }

    /// What `image` holds now, for `restore` to put back.
    func held(_ image: CarriedImage) -> Held {
        Held(
            working: image.working, pending: image.pending, pendingMask: image.pendingMask, dirty: image.dirty,
            stamp: image.stamp, targetRevision: image.targetRevision, awaited: image.awaited,
            writers: image.writers)
    }

    /// Puts `image` back as `held` had it - its image, what waited to be published then and its counts, no
    /// more: writes taken back publish nothing and wake nobody, and what waited before them still does.
    /// Design: docs/design/core/channels.md#the-way-back
    func restore(_ held: Held, to image: CarriedImage) {
        (image.working, image.pending) = (held.working, held.pending)
        (image.pendingMask, image.dirty) = (held.pendingMask, held.dirty)
        (image.stamp, image.targetRevision) = (held.stamp, held.targetRevision)
        (image.awaited, image.writers) = (held.awaited, held.writers)
    }

    /// The host-carried states sent somewhere while a presentation change runs its writes, by their numbers, each with the
    /// lanes of its value the writes sent; nil while none does.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    var recording: [Int32: UInt64]?

    /// Takes an image into this board's keeping.
    func hold(_ image: CarriedImage) {
        images.removeAll { $0.image == nil }
        images.append(WeakImage(image: image))
    }

    /// What a value stands at: the running cycle's image inside a cycle, the newest
    /// write or the last published picture outside one.
    func read(_ image: CarriedImage, lanes: Int) -> CarriedForm {
        let bytes = cycling ? image.working : (image.pending ?? image.published)

        return ImageBytes.carried(of: bytes, lanes: lanes)
    }

    /// Writes a value into the image during a cycle - an engine's write - or into the
    /// pending slot between cycles. `forcing` marks lanes a write means even where the
    /// bytes did not move; `stamping` says the write is one of the state's value - the
    /// destination, on a channel image - which moves the stamp, equal bytes included.
    /// Design: docs/design/core/cycle.md#where-a-write-lands
    func write(_ bytes: [UInt8], to image: CarriedImage, forcing forced: UInt64 = 0, stamping: Bool = true) {
        if stamping { image.stamp &+= 1 }

        let engine = cycling ? FrameArithmetic.engine : nil
        let tracks = engine != nil || !image.writers.isEmpty
        let width = tracks && !image.engineAnimates ? image.channelWidth ?? 0 : 0
        let change: (lanes: UInt64, axes: UInt64)
        if cycling {
            change = CarriedImage.lay(bytes, into: &image.working, channelWidth: width)
            image.dirty |= change.lanes | forced
        } else {
            var slot = image.pending ?? image.working
            change = CarriedImage.lay(bytes, into: &slot, channelWidth: width)
            image.pendingMask |= change.lanes | forced
            image.pending = slot
        }
        if change.lanes & image.targetMask != 0 { image.targetRevision &+= 1 }
        // A presentation change being made notes what its writes send somewhere - an equal value sends nothing - and one
        // made before, its render still to come, has lost it.
        if stamping, recording != nil || !Renderer.shared.changes.isEmpty, let number = image.number {
            let sent = image.engineAnimates ? ~0 : image.valueLanes(in: change.lanes | forced)
            if sent != 0 {
                recording?[number, default: 0] |= sent
                Renderer.shared.changesHear(sent, of: number)
            }
        }

        if change.axes != 0 {
            for (writer, axes) in image.writers where axes & change.axes != 0 {
                let remaining = axes & ~change.axes
                image.writers[writer] = remaining == 0 ? nil : remaining
            }
            if let engine {
                image.awaited |= change.axes
                // Only an axis with its own bit identifies the engine whose write the host answers.
                let owned = width > UInt64.bitWidth ? change.axes & (UInt64.max >> 1) : change.axes
                if owned != 0 { image.writers[engine, default: 0] |= owned }
            }
        }
        if !cycling { UIThreadExecutor.shared.askForTurn() }
    }

    /// Closes what was written to `image` since it was last closed as a crossing of its own: a command's
    /// lanes, its motion and its waiter reach the host together, apart from what was written before and after.
    /// Design: docs/design/core/cycle.md#a-commands-own-crossing
    func seal(_ image: CarriedImage) {
        if cycling {
            guard image.dirty != 0 else { return }

            image.sealed.append((image.nextCrossing, image.working, image.dirty))
            (image.dirty, image.nextCrossing) = (0, image.nextCrossing + 1)
            return
        }
        guard image.pendingMask != 0, let pending = image.pending else { return }

        image.sealed.append((image.nextCrossing, pending, image.pendingMask))
        (image.pendingMask, image.nextCrossing) = (0, image.nextCrossing + 1)
    }

    /// Marks `lanes` of a value as written though no byte of them moved: the host reads it at the next cycle.
    func mark(_ image: CarriedImage, lanes: UInt64) {
        if cycling {
            image.dirty |= lanes
            return
        }

        image.pending = image.pending ?? image.working
        image.pendingMask |= lanes
        UIThreadExecutor.shared.askForTurn()
    }

    /// Takes in what the host wrote: the named lanes only, their dirty bits cleared;
    /// with `keepsUnread`, none written since the host last read it. Answers the
    /// lanes laid. A report naming every lane may change the value's length.
    /// Design: docs/design/core/cycle.md#what-the-host-reports
    @discardableResult
    func told(_ bytes: [UInt8], mask: UInt64, to image: CarriedImage, keepsUnread: Bool = false) -> UInt64 {
        let laid = keepsUnread ? mask & ~image.unread : mask
        var moved: UInt64 = 0

        func lay(into slot: inout [UInt8]) {
            moved = laid == ~0
                ? CarriedImage.lay(bytes, into: &slot)
                : CarriedImage.lay(bytes, into: &slot, only: laid)
        }

        if laid != 0 { image.reports &+= 1 }

        if cycling {
            lay(into: &image.working)
            image.dirty &= ~laid
        } else if var slot = image.pending {
            lay(into: &slot)
            image.pending = slot
            image.pendingMask &= ~laid
            image.dirty &= ~laid
        } else {
            // With no write waiting the host's word is the picture at once: nothing is left for a cycle to latch.
            // Design: docs/design/core/cycle.md#what-the-host-reports
            lay(into: &image.working)
            image.published = image.working
            image.dirty &= ~laid
        }

        // A channel's frame - where it stands, how fast - is no write of the state: its destination moved is one.
        // Design: docs/design/core/cycle.md#what-wakes-an-engine
        if image.channelWidth == nil || moved & image.destinationMask != 0 { image.stamp &+= 1 }
        if moved & image.targetMask != 0 { image.targetRevision &+= 1 }
        return laid
    }

    /// Every state with lanes waiting, in ascending order, with what each holds - the
    /// per-frame read, each crossing with its number. The bits answered are cleared.
    /// Design: docs/design/core/cycle.md#the-per-frame-read
    func dirty() -> [(number: Int32, mask: UInt64, bytes: [UInt8], crossing: Int)] {
        var answered: [(number: Int32, mask: UInt64, bytes: [UInt8], crossing: Int)] = []

        for held in images {
            guard let image = held.image, image.dirty != 0 || !image.sealed.isEmpty else { continue }

            // A state with no number has no reader; a registration later reads it whole. The crossings commands
            // closed come first, in the order they were closed, then what is left.
            if let number = image.number {
                for crossing in image.sealed {
                    answered.append((number, crossing.mask, image.crossing(of: crossing.bytes), crossing.number))
                }
                if image.dirty != 0 {
                    image.settleLaw()
                    answered.append((number, image.dirty, image.crossing(), image.nextCrossing))
                }
            }

            image.sealed = []
            if image.dirty != 0 { (image.dirty, image.nextCrossing) = (0, image.nextCrossing + 1) }
        }

        // By number, a state's crossings in the order they were closed.
        return answered.enumerated()
            .sorted { ($0.element.number, $0.offset) < ($1.element.number, $1.offset) }
            .map(\.element)
    }

    /// One state whole, nothing cleared - what a registration reads; nil where no
    /// state rides that number.
    func whole(_ number: Int32) -> [UInt8]? {
        images.first { $0.image?.number == number }?.image?.crossing()
    }

    /// Registers an engine, which runs from the next cycle. One entry a number: an entry the board still holds
    /// under it - a differ begun afresh numbers from one again - gives way.
    /// Design: docs/design/core/cycle.md#the-board
    func arm(_ entry: EngineEntry) {
        disarm(entry.id)
        engines.append(entry)
        order()
    }

    /// The engines in the order they run: ascending priority, ties by id.
    private func order() {
        engines.sort { ($0.priority, $0.id) < ($1.priority, $1.id) }
    }

    /// Forgets an engine: the view that declared it has gone.
    func disarm(_ id: Int) {
        engines.removeAll { $0.id == id }
    }

    /// Hands an engine a fresh render's closure, priority, role and followed states, and arms it - moved in the order
    /// where its priority changed. Answers whether there was one to hand it to.
    @discardableResult
    func rearm(
        _ id: Int,
        priority: Double,
        animates: Bool,
        following follows: [any EngineWatch],
        with run: @escaping @MainActor (EngineCycle) -> EngineAnswer
    ) -> Bool {
        guard let place = place(of: id) else { return false }

        engines[place].run = run
        engines[place].animates = animates
        engines[place].follow(follows)
        engines[place].armed = true
        if engines[place].priority != priority {
            engines[place].priority = priority
            order()
        }
        return true
    }

    /// Whether this board holds an engine under that number - what a test asks.
    func holds(_ id: Int) -> Bool {
        place(of: id) != nil
    }

    /// Whether anything at all is waiting for a cycle.
    var awake: Bool {
        stirring || written || conversions.isStale
    }

    /// Whether anything waits that a turn answers at once: a write latched or to be, an engine armed or a state it
    /// follows written. An engine going on of its own waits for the display's frame.
    /// Design: docs/design/core/cycle.md#what-wakes-an-engine
    var asked: Bool {
        written || conversions.isStale || engines.contains { $0.asked }
    }

    /// Whether a write waits: one to latch, or one latched the host has not read.
    private var written: Bool {
        images.contains {
            $0.image?.pending != nil || ($0.image?.dirty ?? 0) != 0 || $0.image?.sealed.isEmpty == false
        }
    }

    /// One cycle: what was written latched, the engines with a reason run, and what
    /// they wrote published. A first cycle, or one after a long silence, tells them nought.
    /// A `settling` one is a round of the frame the last cycle worked out, at that frame's
    /// instant: only what was asked runs - an engine armed or stirred - and one going on of
    /// its own waits for the next frame.
    /// Design: docs/design/core/cycle.md#a-frame-settles
    @discardableResult
    func cycle(now instant: Double, reducesMotion: Bool, settling: Bool = false) -> CycleCounts {
        var counts = CycleCounts()
        // One clock: the cycle's instant is the latest frame's this side heard of, a report's or its own.
        frame(at: max(last, instant))
        let now = frameTime
        let started = !settling && (count == 0 || now - last > EngineCycle.mostElapsedMilliseconds)

        if !settling { count &+= 1 }
        cycling = true

        for held in images {
            // What a cycle awaited the host has answered or will not on this frame.
            held.image?.awaited = 0
            guard let image = held.image, let pending = image.pending else { continue }

            image.working = pending
            image.dirty |= image.pendingMask
            image.pending = nil
            image.pendingMask = 0
            counts.latched += 1
        }

        // The destinations written since, carried to what is derived from them, before anything reads them.
        // Design: docs/design/core/channels.md#the-graph-of-destinations
        conversions.settle()

        // A start moves every engine's clock to now: one with a reason runs, told nought.
        if started {
            for place in engines.indices { engines[place].lastRan = now }
        }

        // The animators first, each on what the frame before left, their samples published together; then every
        // other engine, asked for its reason just before its turn, so a write an earlier one made wakes it in the
        // same cycle.
        // Design: docs/design/core/cycle.md#engine-order
        let animators = engines.filter(\.animates).map(\.id)
        let others = engines.filter { !$0.animates }.map(\.id)
        for id in animators + [Self.published] + others {
            if id == Self.published {
                let publish = offered
                offered = []
                publish.forEach { $0() }
                continue
            }
            guard let place = place(of: id), settling ? engines[place].asked : engines[place].due else {
                counts.skipped += 1
                continue
            }
            // One going on of its own ran on this frame and has the next coming: it reads there what stirred it,
            // and runs there the closure a render of this frame handed it.
            if settling, engines[place].awake, engines[place].ranOnFrame == count {
                engines[place].noticed()
                engines[place].armed = false
                counts.skipped += 1
                continue
            }

            // Taken out first: the engine may arm or disarm others as it runs.
            let (run, lastRan) = (engines[place].run, engines[place].lastRan)
            let elapsed = min(max(now - lastRan, 0), EngineCycle.mostElapsedMilliseconds)
            let answer = FrameArithmetic.run(engine: id) {
                run(EngineCycle(now: now, elapsed: elapsed, count: count, reducesMotion: reducesMotion))
            }
            let waits = putOff
            putOff = false

            // The engine may have taken its view, and itself, away. One put off has not run: it keeps its clock
            // and its answer, and runs in the round after the host's.
            // Design: docs/design/core/cycle.md#what-wakes-an-engine
            if let place = self.place(of: id) {
                if waits {
                    engines[place].putOff()
                } else {
                    engines[place].ran(at: now, frame: count, answering: answer)
                }
            }

            if waits { counts.skipped += 1 } else { counts.ran += 1 }
        }

        // And what the engines wrote, before it is published.
        conversions.settle()

        for held in images {
            guard let image = held.image else { continue }

            image.published = image.working

            if image.dirty != 0, let number = image.number {
                counts.written.append(number)
            }
        }

        cycling = false
        counts.awake = stirring
        counts.written.sort()
        last = now

        return counts
    }

    /// The engine running now, by its number; nil between runs.
    private var putOff = false

    /// The engine running waits for the host's answer to what another wrote on this cycle: it has not run.
    /// Design: docs/design/core/channels.md#an-engines-samples
    func putOffRun() {
        putOff = true
    }

    /// The host said `image` anew, `changed` axes of it, by no hand of the user's: an engine that wrote every
    /// one of those a watch asks of made that sample itself, and has seen it - where it had seen all `before`.
    /// Design: docs/design/core/cycle.md#what-wakes-an-engine
    func answered(
        _ image: CarriedImage, changed: UInt64, from before: [(watch: any EngineWatch, axes: UInt64, stamp: Int)]
    ) {
        for (id, wrote) in image.writers {
            // A watch asks of its own axes: what changed of those is the engine's echo where it wrote them all.
            let own = before.filter { changed & $0.axes != 0 && changed & $0.axes & ~wrote == 0 }
            if !own.isEmpty { place(of: id).map { engines[$0].noticed(own.map { ($0.watch, $0.stamp) }) } }
        }
    }

    /// The place in a cycle's order where the animators' samples are published: no engine's number.
    private static let published = Int.min

    /// A clock of its own: the board's time starts over on it, and its next cycle is a start.
    func restartClock() {
        last = 0
        count = 0
        frameTime = 0
        for place in engines.indices { engines[place].ranOnFrame = nil }
    }

    /// Forgets everything - a fresh process's board, for a test.
    func clear() {
        images = []
        engines = []
        readings = []
        sampled = []
        finished = []
        offered = []
        conversions.clear()
        cycling = false
        last = 0
        count = 0
        frameTime = 0
    }

    /// Whether any engine has a reason to run, so the clock is not let go with work
    /// piled up.
    private var stirring: Bool { engines.contains { $0.due } }

    /// Where the engine registered under `id` stands in the running order.
    private func place(of id: Int) -> Int? { engines.firstIndex { $0.id == id } }

    /// An image this board holds, weakly.
    private struct WeakImage {
        weak var image: CarriedImage?
    }
}
