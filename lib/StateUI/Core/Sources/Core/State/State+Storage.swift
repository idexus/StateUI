// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Where a state's value lives: in the storage, or on the image the host carries
// once anything hands the state on.
// Design: docs/design/core/state.md#storage-and-box

extension State {
    /// Where the value lives, one level below the box: a fresh box adopts its
    /// predecessor's storage, so every box that stood for this state shares it.
    /// Internal, so the tests can hold its invariants.
    /// Design: docs/design/core/state.md#storage-and-box
    @usableFromInline
    @MainActor
    final class Storage: AuthorNamed, AnyStateStorage, EngineWatch {
        /// How many times this side wrote the value while it lived here.
        /// Design: docs/design/core/cycle.md#what-wakes-an-engine
        @usableFromInline var written = 0

        /// How many times the state was written, by this side or the host, equal values
        /// included - what an engine following it compares. A frame of where a channel
        /// stands is no write: it moves `presentation`.
        /// Design: docs/design/core/cycle.md#what-wakes-an-engine
        @usableFromInline var stamp: Int { written &+ (image?.stamp ?? 0) }

        /// How many times the host reported the state.
        var reports: Int { image?.reports ?? 0 }

        /// How many times the destination changed - a write this side cannot compare counted too - which is what
        /// a conversion of this state compares.
        /// Design: docs/design/core/channels.md#conversions
        var targetRevision: Int { written &+ (image?.targetRevision ?? 0) }

        /// What follows where the state is shown - a body that read its sample, an engine
        /// sampling it - made at the first such read; it is no image and opens
        /// no channel.
        /// Design: docs/design/core/channels.md#two-reader-sets
        var presentation: PresentationWatch {
            if let made = madePresentation { return made }

            let made = PresentationWatch(of: self)
            madePresentation = made
            return made
        }

        private var madePresentation: PresentationWatch?

        /// What follows one number of a value of several, by its lane - made as an engine first samples it.
        /// Design: docs/design/core/channels.md#an-engines-samples
        var laneWatches: [Int: LaneWatch] = [:]

        /// The sample changed, came or went, or a run shows the value elsewhere: the engines
        /// sampling the state have a reason to run.
        func presentationMoved() {
            madePresentation?.revision &+= 1
        }

        /// The value, once anybody has wanted it; one optional deeper than `Value`, so a
        /// nil value is told from no value yet.
        @usableFromInline var held: Value?

        /// What the value would be, until something asks.
        /// Design: docs/design/core/state.md#the-initial-value-waits
        @usableFromInline var make: (() -> Value)?

        /// Where posts to this state wait for their job, made at the first binding.
        /// Design: docs/design/core/state.md#posting
        var mailroom: Mailroom {
            if let made = madeMailroom { return made }

            let made = Mailroom()
            madeMailroom = made
            return made
        }

        private var madeMailroom: Mailroom?

        /// The parts of this state something took a source of, made at the first.
        /// Design: docs/design/core/state.md#a-parts-source
        var parts: Parts {
            if let made = madeParts { return made }

            let made = Parts()
            madeParts = made
            return made
        }

        @usableFromInline private(set) var madeParts: Parts?

        /// What makes this storage the source of one part of another state; nil for a state of its own.
        var partOf: PartTie<Value>?

        var fieldLent: FieldIdentity? {
            partOf.flatMap { tie in tie.owner.map(tie.road.field(in:)) }
        }

        /// The part's source this storage is the picture of, which lives while the storage does.
        var ofSource: AnyObject?

        /// The storage this one was given up for - a view's state adopted - while that one stands.
        private weak var adopted: Storage?
        private var givenUp = false

        /// Whether a box built later adopted this storage: the element keeps it from then on.
        private var kept = false

        /// Gives this storage up for `other`, which a box built later adopts: a conversion made from it stands for
        /// `other` from now on, and what a binding made before posts here goes to `other`'s mailroom, in one queue
        /// with its own posts. A storage the element keeps is given up for nothing - itself least of all: a view
        /// rendered again after another instance adopted its state holds that state still.
        /// Design: docs/design/core/state.md#storage-and-box
        func giveUp(for other: Storage) {
            other.kept = true
            guard other !== self, !kept else { return }

            givenUp = true
            adopted = other
            madeMailroom?.forward(to: other.mailroom)
        }

        /// The storage this one stands for: itself, or the one it was given up for while that stands - none once
        /// that is gone.
        var standsFor: Storage? {
            givenUp ? adopted?.standsFor : self
        }

        /// What the author calls this state (AuthorNamed.swift).
        var authorName: String?

        /// Names this storage where nothing has yet.
        func name(once name: String) {
            if authorName == nil { authorName = name }
        }

        /// The image the host carries this state on, once anything asks; on the storage,
        /// because its number is issued against it.
        /// Design: docs/design/core/state.md#carried-state
        private(set) var image: CarriedImage? {
            didSet { image.map(tieToItsModel) }
        }

        /// The value's own image beside the channel one, for what sets the state as it stands; nil with one image.
        /// Design: docs/design/core/state.md#two-images-side-by-side
        private(set) var standingImage: CarriedImage? {
            didSet { standingImage.map(tieToItsModel) }
        }

        /// A property of an observable model is asked for its model as the host speaks of it.
        /// Design: docs/design/core/state.md#an-observable-model
        private func tieToItsModel(_ image: CarriedImage) {
            // One worked out from a model's property hears of another model as its sources are reached.
            if let conversion {
                image.catchUp = { [weak conversion] in conversion?.chain.forEach { _ = $0.sources } }
                return
            }
            guard partOf?.road.speaker == .object else { return }

            image.catchUp = { [weak self] in self?.catchUpWithItsModel() }
        }

        /// What answers the value's own image of an animated state, standing one beside the channel image where none
        /// does.
        var standBeside: (() -> CarriedImage)?

        /// The value is another model's from here on, on every image the host carries it on, and so is all worked out from it.
        func renewImages() {
            image?.renew()
            standingImage?.renew()
            for derived in derivations.values { (derived.state as? any AnyStateStorage)?.renewImages() }
        }

        /// How the value is read and written once carried, installed by `carry()` - only
        /// a `CarriedValue` has lanes.
        @usableFromInline var hostRead: (() -> Value)?
        @usableFromInline var hostWrite: ((Value) -> Void)?

        /// How an animated state's value is put somewhere at once, standing still; nil where a
        /// write already is that.
        private var hostSnap: ((Value) -> Void)?

        /// How a destination sent another way than a write is made known to the host's
        /// hook.
        var noted: ((Value) -> Void)?

        /// Takes what the host carries as it stands, answering what puts it back whole.
        var hostHeld: (() -> () -> Void)?

        /// The value wearing the theme last written into a carried state - a color
        /// pair, the accent, a material holding either; the image holds its half in force.
        /// Design: docs/design/core/state.md#themed-colors-on-a-carried-state
        @usableFromInline var themed: Value?

        /// Whether a value turns with the theme or the accent (`ThemedValue`).
        @usableFromInline
        static func wearsTheTheme(_ value: Value) -> Bool {
            (value as? any ThemedValue)?.wearsTheTheme == true
        }

        /// Whether the image is the channel one rather than the value's own lanes.
        /// Design: docs/design/core/state.md#two-images-side-by-side
        private(set) var imageIsChannel = false

        /// Puts the value there - where it is, where it is going, standing still - and keeps it, as every road a
        /// value comes in by does; for a plain value, a write.
        func snap(_ newValue: Value) {
            if let hostSnap {
                themed = Self.wearsTheTheme(newValue) ? newValue : nil
                hostSnap(newValue)
            } else {
                value = newValue
            }
            taken(newValue, landing: true)
        }

        /// Whether the host carries this state.
        var carried: Bool { image != nil }

        /// Puts the lanes named - every lane where nil - where they are bound, standing still: installed with the
        /// channel image.
        var hostLand: ((_ lanes: [Int]?) -> Void)?

        func lawsDisagree(on part: PartIdentity?) {
            guard let part else {
                hostLand?(nil)
                madeParts?.land(nil)
                return
            }

            madeParts?.land(part)
            if let lane = (self as? any AxisOwner)?.lane(of: part) { hostLand?([lane]) }
        }

        /// The animating engine of this state, made as an `engine(animating:)` is first declared
        /// for it.
        /// Design: docs/design/core/channels.md#an-engine-that-animates
        var animatingEngine: AnimatingEngine?

        /// Whether an engine of the application's animates this state now: one is mounted for it, alone.
        var engineAnimates: Bool { animatingEngine?.engine != nil }

        func animatorSettled(_ engine: Int?, disagreeing: Bool) {
            animatingEngine?.settle(engine, ending: disagreeing ? .superseded : .detached)
        }

        /// Whether any build ever read this state - sticky, and what a write consults
        /// before asking for a render.
        /// Design: docs/design/core/invalidation.md#live-readers
        @usableFromInline var readAtBuild = false

        /// The conversion this storage is the derived side of, held weakly to break a
        /// ring (Conversion.swift).
        /// Design: docs/design/core/channels.md#conversions
        weak var conversion: Conversion?

        /// The derived states worked out from this one, by the element and the line that
        /// wrote each conversion - known weakly: the element holds them.
        var derivations: [DerivationKey: DerivedStateRef] = [:]

        /// The derived state a conversion written at `site` keeps - made once for the
        /// element being built, then kept while the element holds it.
        /// Design: docs/design/core/channels.md#conversions
        func derived<Out>(_: Out.Type, at site: PathNumber, make: @escaping () -> Out) -> State<Out>.Storage {
            let key = DerivationScope.key(site)

            if let kept = derivations[key]?.state as? State<Out>.Storage {
                DerivationScope.hold(kept)
                return kept
            }

            let made = State<Out>(making: make).storage
            let heldHere = !DerivationScope.hold(made)

            // Held by this state, it is worked out at once, so nothing it keeps holds this state.
            // Design: docs/design/core/channels.md#conversions
            if heldHere { _ = made.value }

            derivations = derivations.filter { $0.value.state != nil }
            derivations[key] = DerivedStateRef(made, heldHere: heldHere)
            return made
        }

        /// What every read starts with: the renderer hears it, and the state keeps whether a build read it.
        @usableFromInline
        func noteRead() {
            if Renderer.shared.stateRead(self) { readAtBuild = true }
        }

        /// What every write ends with, this side's and the host's: the readers are asked,
        /// and nobody where no build read the state.
        /// Design: docs/design/core/invalidation.md#live-readers
        @usableFromInline
        func askForRender() {
            // No build ever read it: nobody to render for, and this costs one load.
            if readAtBuild {
                Renderer.shared.stateChanged(self)
            }
        }

        init(_ make: @escaping () -> Value) {
            self.make = make
        }

        /// The value, worked out the first time.
        @inlinable
        func settled() -> Value {
            if let make {
                held = make()
                self.make = nil
            }

            // Written just above where it was missing.
            return held!
        }

        /// The value, read or written whole.
        @inlinable
        var value: Value {
            get {
                if let hostRead { return themed ?? hostRead() }

                return settled()
            }
            set {
                if let hostWrite {
                    themed = Self.wearsTheTheme(newValue) ? newValue : nil
                    hostWrite(newValue)
                    return
                }

                held = newValue
                make = nil
                written &+= 1
            }
        }

        /// Whether a write of `value` may land: not from a superseded run, and not a value the state refuses.
        /// Design: docs/design/core/runs.md#a-superseded-run
        @usableFromInline
        func admitsWrite(_ value: Value) -> Bool {
            if FrameArithmetic.running == .canvas {
                complain("A canvas drawing cannot write state. Change the state in an event handler.", code: .stateWriteRefused)
                return false
            }
            // A conversion's arithmetic writes nothing: it is worked out, and may be worked out again.
            // Design: docs/design/core/channels.md#conversions
            guard !ConversionScope.running else {
                complain("`\(authorName ?? "a state")` was written inside a conversion's arithmetic, which reads its "
                    + "sources and writes nothing; the write is refused.")
                return false
            }
            #if DEBUG
            HandlerRun.noteWrite(of: self, named: "`\(authorName ?? "a state")`")
            #endif
            return HandlerRun.admitsWrite(of: authorName) && admits(value)
        }

        /// Whether the state takes `value` - asked on every road a value comes in by, before it lands: a value
        /// refused is said once and lands nowhere.
        /// Design: docs/design/core/state.md#kept-state
        @usableFromInline
        func admits(_ value: Value) -> Bool {
            guard let why = refuses?(value) else { return true }

            complain(why)
            return false
        }

        /// Takes the state as it stands and answers what puts it back so - the value, what the host carries of it
        /// whole and what waited to be published, every count, and what the presentation changes note of it - silently:
        /// nobody is asked, nothing is kept.
        /// Design: docs/design/core/channels.md#the-way-back
        func stager() -> () -> Void {
            let (standing, themedStanding, writtenStanding, carried) = (value, themed, written, hostHeld?())
            let (renderer, recording, changes) = (Renderer.shared, Renderer.shared.board.recording, Renderer.shared.changes)
            return { [weak self] in
                (renderer.board.recording, renderer.changes) = (recording, changes)
                guard let self else { return }
                if let carried {
                    carried()
                } else {
                    self.held = standing
                    self.make = nil
                }
                self.themed = themedStanding
                self.written = writtenStanding
            }
        }

        /// The program writes `value` into this state: where it is derived, by `conversion`'s way back, its sources
        /// taking what it goes back to whole or not at all - refused, and said, with no way back or where the value
        /// is not what the sources make of it. Answers whether the write may go on; a plain state's always may.
        /// Design: docs/design/core/channels.md#the-way-back
        func writtenBack(_ value: Value, by conversion: Conversion?, origin: WriteOrigin = .program) -> Bool {
            guard let conversion else { return true }

            switch conversion.writeBack(value, origin: origin) {
            case .landed:
                return true
            case .refused(let why):
                complain(why)
            case .readOnly:
                complain("`\(authorName ?? "a converted state")` is derived with no way back and was written: it is "
                    + "read-only. Write its source, or give the conversion `back:`.")
            }
            return false
        }

        /// The record this state would hold with the parts of one way back laid into it: each laid over the one
        /// before, then every part read again - a record that cannot hold them all together is none.
        /// Design: docs/design/core/channels.md#the-way-back
        func record(laying parts: [BackCandidate]) -> BackCandidate? {
            let restore = stager()
            defer { restore() }

            for candidate in parts where candidate.part?.lay() != true { return nil }
            guard parts.allSatisfy({ $0.part?.holds() == true }) else { return nil }

            return BackCandidate(record: self, value, from: parts)
        }

        /// Why a state refuses a value it is handed - said once, nothing lands - or nil; set once, as `keep` is.
        /// Design: docs/design/core/state.md#kept-state
        @usableFromInline var refuses: ((Value) -> String?)?

        /// What a state does with every value it takes, whoever writes it - the
        /// program, a binding, the host: a kept state marks its key for saving, a
        /// window's value retargets its window, the application's theme reaches the
        /// host. Set once, by whoever made the state.
        /// Design: docs/design/core/state.md#kept-state
        @usableFromInline var keep: ((Value) -> Void)?

        /// Writes the value and keeps it, so a kept state's save never comes apart
        /// from its write.
        /// Design: docs/design/core/state.md#the-ui-threads-state
        @inlinable
        func write(_ newValue: Value) {
            value = newValue

            if keep != nil || madeParts != nil { taken(newValue, landing: false) }
        }

        /// Where every value the state takes for good ends, by whichever road it came: whoever keeps the state
        /// hears it, and each part with a source takes what the record now holds of it - at once and still for a
        /// landing, as a destination otherwise.
        /// Design: docs/design/core/state.md#a-parts-source
        @usableFromInline
        func taken(_ value: Value, landing: Bool) {
            keep?(value)
            madeParts?.follow(self, landing: landing)
        }

        /// Restores the stored value before the first description. Its parts receive the value silently.
        /// Design: docs/design/core/state.md#kept-state
        func land(kept value: Value) {
            self.value = value
            madeParts?.follow(self, landing: true)
        }

        /// Takes a record one of its parts was put into, and answers whether it landed: the program's write
        /// admitted as any is, a derived state's by its way back; a staged one laid silently.
        func take(_ record: Value, as way: PartPut) -> Bool {
            if way == .staged {
                value = record
                return true
            }
            let origin: WriteOrigin
            if case let .written(by) = way {
                guard admitsWrite(record) else { return false }
                origin = by
            } else {
                origin = .program
            }
            guard writtenBack(record, by: conversion, origin: origin) else { return false }

            if conversion == nil {
                if origin == .user { snap(record) } else { write(record) }
            }
            askForRender()
            return true
        }

    }
}

extension State.Storage where Value: ChannelValue {
    /// The channel image the host carries this state on - a slider's thumb, a
    /// driven property, a scroller's offset, and what a sampling engine reads. A read
    /// answers the destination; a write moves the destination and the host animates
    /// the value there; a landing puts both. A value image that stands stays the value's,
    /// beside it. Nothing, said out loud, where the state is a feed.
    /// Design: docs/design/core/state.md#two-images-side-by-side
    func channelImage() -> CarriedImage? {
        let made: CarriedImage? = {
            if let image, imageIsChannel { return image }

            // A feed is the host's to write: it stays the state's one image.
            if let image, image.door == .feed { return nil }

            // The value's own image, where one stands, stays the value's: the channel has an image of its own.
            let beside = image
            let initial = beside.map { Self.lifted(from: $0) } ?? settled()
            let start = ChannelLanes(initial, law: settled(Array(0..<max(Value.lanes, 1))))

            themed = Self.wearsTheTheme(initial) ? initial : nil
            saysWhatItsLanesLose(initial)
            let made = CarriedImage(ImageBytes.bytes(of: start.carried(in: .current)))

            made.authorName = authorName
            Renderer.shared.board.hold(made)
            made.channelWidth = Value.lanes
            made.presented = { [weak self] in self?.presentationMoved() }
            made.watches = { [weak self] in
                guard let self else { return [] }
                // What follows the sample, and the axes each asks of: the whole of it, or one number.
                return [(presentation, ~0)] + laneWatches.map { (watch: $0.value, axes: CarriedImage.bit(of: $0.key)) }
            }
            made.closed = { [weak self] in self?.animatingEngine?.end(.detached, afterPresentation: false) }
            made.engineMovement = { [weak self] in
                self?.animatingEngine.flatMap { $0.engine == nil ? nil : ($0.sent, $0.ended) }
            }
            image = made
            imageIsChannel = true
            held = nil
            make = nil
            // The destination this side last knew: the host writes it back on landing, and
            // that asks for nothing.
            let known = Known(start.destination)

            hostRead = { Self.channelLanes(on: made).destination }
            hostWrite = { [weak self] target in
                #if DEBUG
                self?.saysWhatItsLanesLose(target)
                #endif
                var lanes = Self.channelLanes(on: made)

                let changed = Self.lanes(changedFrom: lanes.destination, to: target)
                lanes.destination = target

                // A move's own law ended with it: a write travels under the law declared for the state, else the
                // application's - and lands at once on the lanes whose laws disagree.
                // Design: docs/design/core/channels.md#a-law-for-a-binding
                let ruled = self?.traveling(changed)
                let own = ruled?.law ?? lanes.law
                let lawful: [ChannelLaneGroup] = lanes.law == own ? [] : [.law]
                lanes.law = own

                // An engine's state: a newer destination ends the movements handed to the engine before it.
                let engineAnimates = lanes.law.kind == .custom
                if engineAnimates {
                    self?.animatingEngine?.end(.superseded, afterPresentation: false)
                    self?.animatingEngine?.sets()
                }

                // Nobody animates it - no consumer, and no engine: the value lands where it is sent.
                // Design: docs/design/core/state.md#a-state-nobody-wears
                if !engineAnimates, made.consumers == 0 {
                    lanes.value = target
                    lanes.velocity = ChannelLanes<Value>.still
                    known.destination = target
                    Self.lay([.value, .destination, .velocity] + lawful, of: lanes, on: made)
                    return
                }

                known.destination = target
                if let landing = ruled?.landing, !landing.isEmpty {
                    lanes.value = Self.laying(landing, of: target, on: lanes.value)
                    lanes.rest(landing)
                    Self.lay([.value, .destination, .velocity] + lawful, of: lanes, on: made)
                    return
                }
                Self.lay([.destination] + lawful, of: lanes, on: made)
            }
            hostLand = { named in
                var lanes = Self.channelLanes(on: made)
                let bound = named ?? Array(0..<max(Value.lanes, 1))
                let landed = Self.laying(bound, of: lanes.destination, on: lanes.value)
                guard Self.lanes(changedFrom: lanes.value, to: landed).isEmpty == false else { return }

                lanes.value = landed
                lanes.rest(bound)
                Self.lay([.value, .velocity], of: lanes, on: made)
            }
            made.restingLaw = { [weak self] lane in self?.restingLaw(lane: lane) }
            made.settledLaw = { [weak self] lanes in self?.settled(lanes, keeping: self?.channelLanes?.law) ?? .inherited }
            hostSnap = { [weak self] landed in
                var lanes = Self.channelLanes(on: made)

                self?.animatingEngine?.end(.superseded, afterPresentation: false)

                lanes.value = landed
                lanes.destination = landed
                lanes.velocity = ChannelLanes<Value>.still

                known.destination = landed
                Self.lay([.value, .destination, .velocity], of: lanes, on: made)
            }
            noted = { destination in known.destination = destination }
            hostHeld = {
                let (held, destination) = (Renderer.shared.board.held(made), known.destination)
                return {
                    known.destination = destination
                    Renderer.shared.board.restore(held, to: made)
                }
            }
            made.told = { [weak self, unowned made] mask, origin in
                let now = Self.channelLanes(on: made)

                if mask & ChannelLanes<Value>.mask(of: .destination) != 0, !known.stands(at: now.destination) {
                    // The destination moved - a drag, a press: every reader is asked, and a
                    // kept state keeps where it is going. One the state refuses is put back where
                    // it stood, standing still, which the host hears as any write.
                    guard self?.admits(now.destination) ?? true else {
                        made.refusals += 1
                        self?.hostSnap?(known.destination)
                        return
                    }
                    let stood = known.destination
                    known.destination = now.destination
                    self?.themed = nil
                    if self?.reportedToConversion(now.destination, over: stood, by: origin, on: made) == true { return }
                    self?.askForRender()
                    self?.taken(now.destination, landing: true)
                }
            }
            // The value's own image stands beside the channel one: handed every destination, and what a control
            // reports through it lands the state, ending what moved.
            // Design: docs/design/core/state.md#two-images-side-by-side
            let stand: (CarriedImage) -> Void = { [weak self] beside in
                self?.standingImage = beside
                known.followed = { [unowned beside] destination in
                    Renderer.shared.board.write(ImageBytes.bytes(of: destination.carried(in: .current)), to: beside)
                }
                beside.told = { [weak self, unowned beside] _, origin in
                    let value = Self.lifted(from: beside)
                    guard !known.stands(at: value) else { return }
                    guard self?.admits(value) ?? true else {
                        beside.refusals += 1
                        return known.followed?(known.destination) ?? ()
                    }

                    let stood = known.destination
                    self?.hostSnap?(value)
                    self?.themed = nil
                    if self?.reportedToConversion(value, over: stood, by: origin, on: beside) == true { return }
                    self?.askForRender()
                    self?.taken(value, landing: true)
                }
            }
            standBeside = { [weak self] in
                if let standing = self?.standingImage { return standing }

                let beside = CarriedImage(ImageBytes.bytes(of: known.destination.carried(in: .current)))
                beside.authorName = self?.authorName
                Renderer.shared.board.hold(beside)
                stand(beside)
                return beside
            }
            if let beside { stand(beside) }

            return made
        }()

        if made == nil {
            complain("`\(authorName ?? "a state")` is a feed - the host writes it, what an element's host measures - "
                + "and was handed to something that animates it, or its channel was read. Declare a second state for "
                + "what is animated.")
        }

        return made
    }

    /// The channel image, made now if nothing has yet - or nothing, quietly, where the state is a feed. What
    /// a binding's `shown` reads through.
    func quietChannelImage() -> CarriedImage? {
        if imageIsChannel { return image }
        if let image, image.door == .feed { return nil }

        return channelImage()
    }

    /// The image the host moves this state on, while it has a channel there; nil where nothing consumes
    /// it. Asking carries nothing.
    var shownChannel: CarriedImage? {
        guard imageIsChannel, let image, image.hasChannel else { return nil }

        return image
    }

    /// The channel's lanes as they stand, read without recording.
    var channelLanes: ChannelLanes<Value>? {
        guard imageIsChannel, let image else { return nil }

        return Self.channelLanes(on: image)
    }

    /// Writes `groups` of the channel's lanes and leaves every other lane as it lies; the board
    /// finds which moved, and `forcing` marks lanes a write means even unmoved.
    /// Design: docs/design/core/channels.md#writing-a-group-of-lanes
    func lay(_ groups: [ChannelLaneGroup], of lanes: ChannelLanes<Value>, forcing: UInt64 = 0) {
        guard imageIsChannel, let image else { return }

        Self.lay(groups, of: lanes, on: image, forcing: forcing)
    }

    /// Tells the storage a destination sent by another road than a write, so the host
    /// writing it back on landing asks for nothing - and keeps the pair it wears, as a
    /// write does, or lets go of the one it kept.
    /// Design: docs/design/core/state.md#themed-colors-on-a-carried-state
    func noteDestination(_ destination: Value) {
        themed = Self.wearsTheTheme(destination) ? destination : nil
        noted?(destination)
    }

    /// Takes the destination a movement sent as the state's value, as a write does - the readers asked, a kept
    /// state keeping it - its lanes laid already, on the movement's own law.
    /// Design: docs/design/core/channels.md#moving-and-waiting
    func moved(to destination: Value) {
        noteDestination(destination)
        askForRender()
        taken(destination, landing: false)
    }

    /// Says, once, that `value` holds more than its lanes: carried, the state is rebuilt of its lanes alone.
    /// Design: docs/design/core/state.md#carried-state
    func saysWhatItsLanesLose(_ value: Value) {
        guard !Self.wearsTheTheme(value), Value(carried: value.carried(in: .current)) != value else { return }

        complain("`\(authorName ?? "a state")` holds something its lanes do not say - of a layout's parameters, a "
            + "stored property no axis names. The host carries the state by its lanes, and the rest is lost. "
            + "Keep the rest in a state of its own.")
    }

    /// Lets go of the pair a stopped value no longer stands for.
    /// Design: docs/design/core/state.md#themed-colors-on-a-carried-state
    func stoppedWhereItStands() {
        themed = nil
    }

    /// The destination this side last knew, shared by three closures.
    @MainActor
    private final class Known {
        var destination: Value {
            didSet { followed?(destination) }
        }

        init(_ destination: Value) { self.destination = destination }

        /// What is handed every destination as this side comes to know it: the value's own image beside the
        /// channel one.
        var followed: ((Value) -> Void)?

        /// Whether a destination is the one already known, lane for lane.
        func stands(at other: Value) -> Bool {
            ImageBytes.bytes(of: destination.carried(in: .current)) == ImageBytes.bytes(of: other.carried(in: .current))
        }
    }

    /// The channel's lanes as they stand on `image`, or lanes at nought where they stand for none.
    private static func channelLanes(on image: CarriedImage) -> ChannelLanes<Value> {
        ChannelLanes<Value>(
            carried: Renderer.shared.board.read(image, lanes: ChannelLanes<Value>.lanes))
            ?? ChannelLanes(nothing)
    }

    /// Writes `groups` of the channel's lanes, each in the theme in force, over the lanes as they
    /// lie: a value read back through its type - a color's eight bits a channel - is not
    /// always the lanes it was read from, and a lane rewritten so reads as moved.
    /// Design: docs/design/core/channels.md#writing-a-group-of-lanes
    private static func lay(
        _ groups: [ChannelLaneGroup], of lanes: ChannelLanes<Value>, on image: CarriedImage, forcing: UInt64 = 0
    ) {
        let board = Renderer.shared.board
        guard case .lanes(let written) = lanes.carried(in: .current) else { return }
        // A write of the destination is a write of the state; any other group moves no stamp.
        let stamping = groups.contains(.destination)
        guard case .lanes(var lanes) = board.read(image, lanes: ChannelLanes<Value>.lanes),
              lanes.count == written.count
        else {
            board.write(ImageBytes.bytes(of: .lanes(written)), to: image, forcing: forcing, stamping: stamping)
            return
        }

        for group in groups {
            for lane in ChannelLanes<Value>.range(of: group) { lanes[lane] = written[lane] }
        }

        board.write(ImageBytes.bytes(of: .lanes(lanes)), to: image, forcing: forcing, stamping: stamping)
    }
}

extension State.Storage where Value: CarriedValue {
    /// Publishes a destination worked out for a derived state: written where it differs, lane for lane - a
    /// destination alone, so a host showing the state takes it there under the law declared for it - and the
    /// readers asked where `asking` says. An equal one is nothing: no revision, no movement begun again.
    /// Design: docs/design/core/channels.md#conversions
    func publish(_ destination: Value, asking: Bool) {
        guard ImageBytes.bytes(of: destination.carried(in: .current)) != ImageBytes.bytes(of: value.carried(in: .current))
        else { return }

        write(destination)

        if asking { askForRender() }
    }

    /// The host wrote `value` into this state through `image`, over the one that `stood`. A derived state hands the
    /// user's to its way back - the sources take it whole or not at all - and stands again at what its sources make,
    /// or, where none of them says anything, at what stood; no other report goes back. Answers whether the state is a
    /// derived one.
    /// Design: docs/design/core/channels.md#the-way-back
    func reportedToConversion(_ value: Value, over stood: Value, by origin: WriteOrigin, on image: CarriedImage) -> Bool {
        guard let conversion else { return false }

        var landed = !origin.isTheUsers
        if origin.isTheUsers {
            switch conversion.writeBack(value, origin: origin) {
            case .landed:
                keep?(value)
                landed = true
            case .refused(let why):
                image.refusals += 1
                complain(why)
            case .readOnly: image.refusals += 1
            }
        }
        // What the sources make of it, the round trip's value where the way back is no exact inverse.
        if !conversion.land(), !landed {
            snap(stood)
            askForRender()
        }
        return true
    }

    /// The image the host carries this state on as its own lanes, made once from the
    /// value as it stands - for an animated state, the one standing beside its channel's.
    /// Design: docs/design/core/state.md#carried-state
    func carry() -> CarriedImage? {
        let made: CarriedImage? = {
            // An animated state's own image stands beside its channel one.
            if let image { return imageIsChannel ? standBeside?() : image }

            let initial = settled()
            let bytes = ImageBytes.bytes(of: initial.carried(in: .current))
            let made = CarriedImage(bytes)

            themed = Self.wearsTheTheme(initial) ? initial : nil

            made.authorName = authorName
            Renderer.shared.board.hold(made)

            image = made
            held = nil
            make = nil

            // The bytes this side last knew: a host write putting them back asks nothing.
            // Design: docs/design/core/state.md#what-the-host-writes-back
            let known = KnownBytes(bytes)

            hostRead = { Self.lifted(from: made) }
            hostWrite = { value in
                let bytes = ImageBytes.bytes(of: value.carried(in: .current))
                known.bytes = bytes
                Renderer.shared.board.write(bytes, to: made)
            }
            hostHeld = {
                let (held, bytes) = (Renderer.shared.board.held(made), known.bytes)
                return {
                    known.bytes = bytes
                    Renderer.shared.board.restore(held, to: made)
                }
            }

            // A host write ends where this side's do, the storage deciding by its readers; a
            // value it refuses is put back, which the host hears as any write.
            made.told = { [weak self, unowned made] _, origin in
                let value = Self.lifted(from: made)
                let now = ImageBytes.bytes(of: value.carried(in: .current))

                guard now != known.bytes else { return }
                guard self?.admits(value) ?? true else {
                    made.refusals += 1
                    return Renderer.shared.board.write(known.bytes, to: made)
                }

                let stood = ImageBytes.carried(of: known.bytes, lanes: Value.lanes)
                known.bytes = now
                self?.themed = nil
                if self?.reportedToConversion(
                    value, over: Value(carried: stood) ?? value, by: origin, on: made) == true { return }
                self?.askForRender()
                self?.taken(value, landing: true)
            }

            return made
        }()

        return made
    }

    /// The bytes this side last knew, shared by the writer and the host's hook.
    @MainActor
    private final class KnownBytes {
        var bytes: [UInt8]

        init(_ bytes: [UInt8]) { self.bytes = bytes }
    }

    /// Lays the half in force of a value wearing the theme and makes the element being built the
    /// theme's reader.
    /// Design: docs/design/core/state.md#themed-colors-on-a-carried-state
    func wearThemedPair() {
        guard let themed, let hostRead, let hostWrite else { return }

        // The reads that make this element the theme's reader, and the system's colors'.
        _ = StandardEnvironment.application.info.theme
        _ = StandardEnvironment.application.info.accentColor
        _ = StandardEnvironment.application.info.color(of: .text)

        guard ImageBytes.bytes(of: themed.carried(in: .current)) != ImageBytes.bytes(of: hostRead().carried(in: .current)) else { return }

        hostWrite(themed)
    }

    /// The value as the lanes stand, or `nothing` where they stand for none.
    static func lifted(from image: CarriedImage) -> Value {
        Value(carried: Renderer.shared.board.read(image, lanes: Value.lanes))
            ?? nothing
    }

    /// What a value answers where its bytes stand for none of its type - every lane
    /// nought, or empty text. Only a faulty host causes it, and a frame frozen beats
    /// a trap.
    private static var nothing: Value {
        Value(carried: .lanes(Array(repeating: 0, count: max(Value.lanes, 0))))
            ?? Value(carried: .string(""))!
    }
}
