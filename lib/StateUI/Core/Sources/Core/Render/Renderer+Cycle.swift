// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The renderer's half of the display cycle: the number the host quotes each
// carried state by, the board, and the host's reports and cycles.
// Design: docs/design/core/cycle.md#state-numbers

extension Renderer {
    /// Forgets an engine - what an element leaving the tree owes.
    func disarm(_ id: Int) {
        board.disarm(id)
    }

    /// The number the host quotes this value by, issued once and kept on it.
    /// Design: docs/design/core/cycle.md#state-numbers
    func number(for image: CarriedImage) -> Int32 {
        if let issued = image.number { return issued }

        let issued = nextNumber
        nextNumber += 1
        image.number = issued

        states[issued] = { [weak image] in image }

        return issued
    }

    /// Reads one state attachment for a Swift host: the whole image, or nil for an
    /// inward-only, stale or orphaned attachment.
    func hostValue(for attachment: HostStateAttachment) -> CarriedForm? {
        guard attachment.direction != .in,
              let storage = storage(of: attachment.state),
              storage.door == attachment.door,
              let bytes = board.whole(attachment.state)
        else { return nil }

        return ImageBytes.carried(
            of: bytes,
            lanes: attachment.door == .text ? 0 : LaneCount.own)
    }

    /// Takes one native control's report into the state's image, for a Swift host.
    /// Text crosses whole and plain values and feeds name every lane; an animated
    /// property reports through its channel instead.
    func hostReported(
        _ value: CarriedForm,
        through attachment: HostStateAttachment,
        origin: WriteOrigin
    ) -> Bool {
        guard attachment.direction != .out,
              attachment.door == .text || attachment.door == .plain || attachment.door == .feed,
              let storage = storage(of: attachment.state),
              storage.door == attachment.door,
              !storage.speaksOfTheModelBefore()
        else { return false }

        let mask: UInt64

        switch (attachment.door, value) {
        case (.text, .string):
            mask = ~0

        case (.plain, .lanes(let lanes)), (.feed, .lanes(let lanes)):
            let expected = board.read(storage, lanes: LaneCount.own)

            guard case .lanes(let current) = expected, current.count == lanes.count else {
                return false
            }

            mask = Self.laneMask(lanes.count)

        default:
            return false
        }

        board.told(ImageBytes.bytes(of: value), mask: mask, to: storage)

        // After the board holds the reported value, which the callback reads.
        storage.told?(mask, origin)
        return true
    }

    /// Takes the groups of a channel's lanes a native animation changed; the law, the waiter
    /// and the stop count stay the state's. Reported lanes are never echoed back; a
    /// state an engine animates takes no report.
    /// Design: docs/design/core/cycle.md#what-the-host-reports
    func hostReported(
        _ reported: HostChannelLanes,
        updating groups: HostChannelLaneGroups,
        through attachment: HostStateAttachment,
        at time: Double,
        origin: WriteOrigin
    ) -> Bool {
        guard attachment.direction != .out,
              attachment.door == .animated,
              !groups.isEmpty,
              let storage = storage(of: attachment.state),
              storage.door == attachment.door,
              !storage.engineAnimates,
              !storage.speaksOfTheModelBefore(),
              let bytes = board.whole(attachment.state)
        else { return false }

        let current = ImageBytes.carried(of: bytes, lanes: LaneCount.own)
        guard let standing = HostBoundary.channelLanes(from: current),
              reported.value.count == standing.value.count,
              reported.destination.count == standing.destination.count,
              reported.velocity.count == standing.velocity.count,
              reported.value.allSatisfy(\.isFinite),
              reported.destination.allSatisfy(\.isFinite),
              reported.velocity.allSatisfy(\.isFinite)
        else { return false }

        let width = standing.value.count
        var lanes = standing.value
            + standing.destination
            + standing.velocity
            + LawLanes.lanes(of: standing.law)
            + [Double(standing.completion ?? 0), Double(standing.stopped)]
        var mask: UInt64 = 0

        func replace(_ values: [Double], at start: Int) {
            for (offset, value) in values.enumerated() {
                lanes[start + offset] = value
                mask |= CarriedImage.bit(of: start + offset)
            }
        }

        if groups.contains(.value) { replace(reported.value, at: 0) }
        if groups.contains(.destination) { replace(reported.destination, at: width) }
        if groups.contains(.velocity) { replace(reported.velocity, at: width * 2) }

        // The report speaks of the lanes the host last read: a lane written since stands.
        let laid = board.told(ImageBytes.bytes(of: .lanes(lanes)), mask: mask, to: storage, keepsUnread: true)

        // The channel's own word of this frame, whole - what a sample is, whatever this side wrote since.
        // Design: docs/design/core/channels.md#the-sample
        board.frame(at: time)
        let said = ChannelSample(value: reported.value, destination: reported.destination, velocity: reported.velocity)
        let (before, echoes) = (storage.sample, !origin.isTheUsers && !storage.writers.isEmpty)
        let stamps = echoes ? (storage.watches?() ?? []).map { (watch: $0.watch, axes: $0.axes, stamp: $0.watch.stamp) } : []
        storage.took(said)
        // The answer to an engine's own write is the sample that engine made.
        if echoes { board.answered(storage, changed: said.axes(changedFrom: before), from: stamps) }
        storage.told?(laid, origin)
        return true
    }

    /// Runs the display's cycle - or a settling round of the frame it worked out - and takes the typed values
    /// it published.
    func hostCycle(now: Double, reducesMotion: Bool, settling: Bool = false) -> HostCycleResult {
        let report = board.cycle(now: now, reducesMotion: reducesMotion, settling: settling)
        let changes = board.dirty().compactMap { entry -> HostStateChange? in
            guard let storage = storage(of: entry.number), let kind = storage.door else {
                return nil
            }

            let renewed = storage.renewed
            storage.renewed = false
            return HostStateChange(
                state: entry.number,
                changed: entry.mask,
                value: ImageBytes.carried(
                    of: entry.bytes,
                    lanes: kind == .text ? 0 : LaneCount.own),
                renewed: renewed, crossing: entry.crossing)
        }

        let (finished, stirred) = (board.finished, board.stirred)
        board.finished = []
        board.stirred = []
        return HostCycleResult(changes: changes, continues: report.awake, finished: finished, stirred: stirred)
    }

    /// A mask naming `count` lanes, including values wider than one word.
    private static func laneMask(_ count: Int) -> UInt64 {
        if count >= 64 { return ~0 }
        if count <= 0 { return 0 }
        return (UInt64(1) << UInt64(count)) - 1
    }

    /// Whether anything is waiting for a cycle.
    func cycleAwake() -> Bool {
        board.awake
    }

    /// Whether the board waits on something a turn answers at once, an engine going on of its own aside.
    func cycleAsked() -> Bool {
        board.asked
    }

    /// A state by its number, or nil where none rides it any more.
    func storage(of number: Int32) -> CarriedImage? {
        let found = states[number]

        guard let storage = found?() else {
            states[number] = nil
            return nil
        }

        return storage
    }

    /// A runtime brought a clock of its own: the board's time starts over on it.
    func clockStarted() {
        board.restartClock()
    }

    /// Puts the numbering back to a fresh process's, for the tests, whose
    /// assertions name state numbers. The tree that stood is released first,
    /// as it names its states by number, and what its leaving booked is dropped.
    func clearStates() {
        releaseTree()
        _ = differ.takeFoundHandlers()

        let issued = Array(states.values)
        states.removeAll()

        for storage in issued {
            storage()?.number = nil
        }

        nextNumber = 1
        board.clear()
        motionDeclarations.clear()
    }
}
