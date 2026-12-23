// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/core/cycle.md#three-copies-of-a-value
/// What a carried state's value is, across every render - the bytes both sides
/// read, kept as three copies: the image the running cycle works on, the last
/// completed cycle's, and a write waiting to be latched.
@MainActor
final class CarriedImage: AuthorNamed {
    /// What the cycle running now is working on.
    var working: [UInt8]

    /// The last completed cycle's, which is what everything outside reads.
    var published: [UInt8]

    /// A write made outside a cycle, waiting to be latched.
    var pending: [UInt8]?

    /// Which of that write's lanes actually changed.
    var pendingMask: UInt64 = 0

    /// Which lanes were written since they were last read; bit 63 is every lane from 63 on.
    var dirty: UInt64 = 0

    /// The crossings commands closed since the host last read the state: each its number, its bytes and the lanes it named;
    /// and the number of the crossing that what is written now goes by, closed by a command or as the host reads it.
    /// Design: docs/design/core/cycle.md#a-commands-own-crossing
    var sealed: [(number: Int, bytes: [UInt8], mask: UInt64)] = []
    var nextCrossing = 1

    /// The lanes written that the host has yet to read, in whatever crossing they wait.
    var unread: UInt64 { sealed.reduce(dirty | pendingMask) { $0 | $1.mask } }

    /// The waiters of the movements sent on this image that may still wait.
    var waiters: [Int] = []

    /// How many times the value was written, equal bytes included - what an engine following the state compares.
    /// On a channel image a write is one of its destination: a frame of where it stands moves the sample instead.
    /// Design: docs/design/core/cycle.md#what-wakes-an-engine
    var stamp: Int = 0

    /// How many host reports laid anything on it.
    var reports: Int = 0

    /// How many of the user's values reported through it the state refused - its own word, or a conversion's with no such
    /// way back: none of them is an event.
    /// Design: docs/design/core/channels.md#the-way-back
    var refusals: Int = 0

    /// How many times the value's bytes changed - a channel image's destination lanes - which a conversion compares.
    /// Design: docs/design/core/channels.md#conversions
    var targetRevision: Int = 0

    /// The lanes whose change is a change of the state's value: a channel image's destination, else every lane.
    var targetMask: UInt64 { channelWidth == nil ? ~0 : destinationMask }

    /// The number the host quotes it back by, once anything has asked.
    var number: Int32?

    /// How many consumers the host carries it for - a property of a live element showing it, an engine following
    /// its channel, a reading of it; nought is a state with no channel, whatever its number.
    /// Design: docs/design/core/state.md#a-state-nobody-wears
    var consumers = 0

    /// Whether the host has a channel for it, as the last walk settled: a consumer stood when the walk ended.
    /// Design: docs/design/core/channels.md#a-channels-life
    private(set) var hasChannel = false

    /// How many times what the channel shows began anew: a first consumer after none, another model, a place lost.
    private(set) var generation = 0

    /// How wide the value of a channel image is, in lanes; nil for an image that is the value itself.
    var channelWidth: Int?

    /// The host's last report of where the value stands, whole and of one frame; nil with no channel.
    /// Design: docs/design/core/channels.md#the-sample
    private(set) var sample: ChannelSample?

    /// What hears that the sample changed, came or went.
    var presented: (() -> Void)?

    /// Axes engines wrote in the cycle under way, each engine's of this frame, and what follows the sample.
    var awaited: UInt64 = 0
    var writers: [Int: UInt64] = [:]
    var watches: (() -> [(watch: any EngineWatch, axes: UInt64)])?

    /// What hears that the channel closed with its last consumer.
    var closed: (() -> Void)?

    /// What the author calls it - the reflection walk's, as a state's is.
    var authorName: String?

    /// Which of the host's doors the value goes through, which says where its law lies.
    var door: AttachmentDoor?

    /// What the host is told the lanes are read as; nil for text.
    var laneKind: LaneKind?

    /// What `.inherited` means on this state: the application's motion, as the differ last read it.
    /// Design: docs/design/core/channels.md#which-motion
    var inherited: MotionLaw = .inherited

    /// The law the number on a lane comes to rest under where nothing names one - the state's, set as the image
    /// is made; nil where an engine animates it.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    var restingLaw: ((_ lane: Int) -> MotionLaw?)?

    /// The law the lanes a write sent travel under as they cross - the state's, set as the image is made.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    var settledLaw: ((_ lanes: [Int]) -> MotionLaw)?

    /// What runs after the host wrote this value, handed the lanes it wrote.
    var told: ((UInt64, WriteOrigin) -> Void)?

    /// Whether any build read the channel's lanes off this image.
    /// Design: docs/design/core/channels.md#two-reader-sets
    var readAtBuild = false

    init(_ bytes: [UInt8]) {
        working = bytes
        published = bytes
    }

    /// Its number leaves the renderer's table with it, which nothing else would sweep.
    isolated deinit {
        if let number {
            Renderer.shared.states[number] = nil
        }
    }

    /// The lanes of a channel image's destination; nought for an image that is the value itself.
    var destinationMask: UInt64 {
        guard let channelWidth else { return 0 }

        return (channelWidth..<(channelWidth * 2)).reduce(into: UInt64(0)) { $0 |= Self.bit(of: $1) }
    }

    /// The lanes of the value that a write of `lanes` sends somewhere, the first the lowest bit; every one where a bit is not
    /// a lane's own. Design: docs/design/core/channels.md#a-change-and-what-it-started
    func valueLanes(in lanes: UInt64) -> UInt64 {
        let sent = lanes & targetMask
        guard sent != 0, let width = channelWidth, width * 2 <= 63 else { return sent == 0 ? 0 : ~0 }
        return sent >> UInt64(width)
    }

    /// By which crossing each of the value's `lanes` goes that the host has yet to read: the last it waits in, which carries
    /// what was written last.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    func crossings(of lanes: UInt64) -> [HostSentCrossing] {
        var (left, found): (UInt64, [HostSentCrossing]) = (lanes, [])
        func take(_ number: Int, _ mask: UInt64) {
            let own = left & valueLanes(in: mask)
            guard own != 0 else { return }
            found.append(HostSentCrossing(number: number, lanes: own))
            left &= ~own
        }
        take(nextCrossing, dirty | pendingMask)
        for closed in sealed.reversed() { take(closed.number, closed.mask) }
        return found.reversed()
    }

    /// Takes the host's report of where the value stands; the same report again is no change.
    func took(_ sample: ChannelSample) {
        guard hasChannel, self.sample != sample else { return }

        self.sample = sample
        presented?()
    }

    /// Settles the channel after a walk: opened with a first consumer, a new generation; closed with the last one
    /// gone, its sample with it. Answers whether the channel closed.
    /// Design: docs/design/core/channels.md#a-channels-life
    @discardableResult
    func settleChannel() -> Bool {
        if consumers > 0, !hasChannel {
            hasChannel = true
            generation &+= 1
            return false
        }

        guard consumers == 0, hasChannel else { return false }

        hasChannel = false
        if sample != nil {
            sample = nil
            presented?()
        }
        closed?()
        return true
    }

    /// Ends the movement of a channel nobody is left on: the value at its destination, still, its waiter answered
    /// `.detached`. Nothing for an image that is not walked.
    /// Design: docs/design/core/channels.md#a-channels-life
    func detachRun() {
        let board = Renderer.shared.board
        guard door == .animated, case .lanes(var lanes) = board.read(self, lanes: LaneCount.own),
              let law = LawLanes.within(.animated, lanes: lanes.count)
        else { return }

        let (width, completion) = (law / 3, lanes[law + LawLanes.lanes])
        for lane in 0..<width {
            lanes[lane] = lanes[width + lane]
            lanes[width * 2 + lane] = 0
        }
        lanes[law + LawLanes.lanes] = 0
        // What commands had yet to send ends with the channel: whoever reads the state next reads where it stands, still.
        let unsent = !sealed.isEmpty
        sealed = []
        let whole = unsent ? (0..<(width * 3)).reduce(UInt64(0)) { $0 | Self.bit(of: $1) } : 0
        board.write(ImageBytes.bytes(of: .lanes(lanes)), to: self, forcing: whole, stamping: false)
        if let id = Int(exactly: completion), id != 0 { HostBoundary.complete(id, as: .detached) }
        for id in waiters { HostBoundary.complete(id, as: .detached) }
        waiters = []
    }

    /// What the channel showed is over: its movement ends, and a handle taken on it commands nothing more.
    func endGeneration() {
        detachRun()
        generation &+= 1
    }

    /// Whether the value came to be another model's since the host last read it: what the host says of it
    /// until it is told speaks of the model before, and is refused.
    /// Design: docs/design/core/state.md#an-observable-model
    var renewed = false

    /// What brings the value up with its model, and whether the host's word of it now is of the model before.
    var catchUp: (() -> Void)?

    func speaksOfTheModelBefore() -> Bool {
        catchUp?()
        return renewed
    }

    /// The value is another model's from here on: its movement ends, and a host that reads it is told with its
    /// next crossing - which this makes one, where no lane moved.
    func renew() {
        endGeneration()
        guard number != nil else { return }

        renewed = true
        Renderer.shared.board.mark(self, lanes: 1)
    }

    /// The movement an engine of the application's makes of this state: how many destinations it was handed, and how the
    /// last one's ended, nil while it is under way; nil with no engine.
    var engineMovement: (() -> (sent: Int, ended: HostMotionResult?)?)?

    /// Whether an engine of the application's animates this state, which the host
    /// only wears.
    var engineAnimates: Bool {
        guard door == .animated, let at = LawLanes.within(.animated, lanes: published.count / 8) else { return false }

        return ImageBytes.lane(at, of: published) == LawLanes.custom
    }

    /// Lays on what a write sent, as it crosses, the law settled now: a law changed after the write and before its
    /// crossing is the one it travels under; a command's crossing is sealed with its own.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    func settleLaw() {
        guard door == .animated, let width = channelWidth, let at = LawLanes.within(.animated, lanes: working.count / 8)
        else { return }

        let sent = (0..<width).filter { dirty & Self.bit(of: width + $0) != 0 }
        guard !sent.isEmpty, let law = settledLaw?(sent) else { return }

        var bytes = working
        ImageBytes.lay(LawLanes.lanes(of: law), at: at, into: &bytes)
        guard bytes != working else { return }

        (working, published) = (bytes, bytes)
        dirty |= (at..<(at + LawLanes.lanes)).reduce(0) { $0 | Self.bit(of: $1) }
    }

    /// The published bytes as the host must read them: an inherited law resolved, and
    /// a `.custom` value handed over as its own destination.
    /// Design: docs/design/core/channels.md#the-law-on-the-image
    func crossing(of sealed: [UInt8]? = nil) -> [UInt8] {
        let published = sealed ?? self.published
        guard let door = door,
              let at = LawLanes.within(door, lanes: published.count / 8)
        else { return published }

        switch ImageBytes.lane(at, of: published) {
        case LawLanes.inherited:
            var bytes = published

            ImageBytes.lay(LawLanes.lanes(of: inherited), at: at, into: &bytes)

            return bytes

        case LawLanes.custom where door == .animated:
            // Under `.custom` the engine's value is the host's destination, under no law.
            let width = (published.count / 8 - LawLanes.lanes - 2) / 3
            var bytes = published

            ImageBytes.lay((0..<width).map { ImageBytes.lane($0, of: published) }, at: width, into: &bytes)
            ImageBytes.lay(LawLanes.lanes(of: MotionLaw.none), at: at, into: &bytes)

            return bytes

        default:
            return published
        }
    }

    /// Lays a value into a slot lane by lane, answering which lanes changed - bit for
    /// bit, so -0.0 and a NaN are what they are.
    /// Design: docs/design/core/cycle.md#where-a-write-lands
    nonisolated static func lay(_ bytes: [UInt8], into slot: inout [UInt8]) -> UInt64 {
        lay(bytes, into: &slot, channelWidth: 0).lanes
    }

    nonisolated static func lay(
        _ bytes: [UInt8], into slot: inout [UInt8], channelWidth width: Int
    ) -> (lanes: UInt64, axes: UInt64) {
        if slot.count != bytes.count {
            slot = bytes
            return (~0, ~(UInt64.max << width))
        }

        var moved: UInt64 = 0
        var axes: UInt64 = 0

        for lane in stride(from: 0, to: bytes.count, by: 8) {
            var same = true

            for byte in lane..<min(lane + 8, bytes.count) where slot[byte] != bytes[byte] {
                same = false
                slot[byte] = bytes[byte]
            }

            if !same {
                let index = lane / 8
                moved |= bit(of: index)
                if index < width * 3 { axes |= bit(of: index % width) }
            }
        }

        return (moved, axes)
    }

    /// Lays only the named lanes, answering which of them changed - a host's report.
    nonisolated static func lay(_ bytes: [UInt8], into slot: inout [UInt8], only mask: UInt64) -> UInt64 {
        // A report speaks about lanes, never about shape: what it does not name stands.
        // Design: docs/design/core/cycle.md#what-the-host-reports
        let reach = min(slot.count, bytes.count)
        var moved: UInt64 = 0

        for lane in 0..<((reach + 7) / 8) where mask & bit(of: lane) != 0 {
            var same = true

            for byte in (lane * 8)..<min(lane * 8 + 8, reach) where slot[byte] != bytes[byte] {
                same = false
                slot[byte] = bytes[byte]
            }

            if !same {
                moved |= bit(of: lane)
            }
        }

        return moved
    }

    /// The dirty bit of one lane: its own, or the last for lanes past 63.
    nonisolated static func bit(of lane: Int) -> UInt64 { 1 << UInt64(min(lane, 63)) }
}
