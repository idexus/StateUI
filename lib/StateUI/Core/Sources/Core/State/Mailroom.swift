// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// What has been posted to one state and not yet written, in the order posted - each entry a part of the state and
/// what waits for it - written by one job of `MainActor`'s.
/// Design: docs/design/core/state.md#posting
final class Mailroom: Sendable {
    private struct Waiting {
        var entries: [any PostEntry] = []
        var booked = false

        /// The mailroom of the state this one's was given up for, where every post goes from then on.
        var forwarded: Mailroom?
    }

    private let waiting = Mutex(Waiting())

    /// Where each post stands in the order posted, across every mailroom.
    private static let posted = Atomic<UInt64>(0)

    /// Sends every post from now on to `other`, and what waits here with them, each step at its place in the order
    /// posted: this mailroom's state was given up for `other`'s - a view's state adopted.
    func forward(to other: Mailroom) {
        guard other !== self else { return }

        let moved = waiting.withLock { waiting in
            waiting.forwarded = other
            defer { waiting.entries = [] }
            return waiting.entries
        }
        if !moved.isEmpty { other.take(moved) }
    }

    /// Replaces whatever waits for this part, and for every part of it, with a value - posted last, it lands last.
    func post<Target: PostTarget>(_ value: Target.Value, through target: Target) where Target.Value: Sendable {
        post(value, through: target, order: Self.posted.add(1, ordering: .relaxed).newValue)
    }

    private func post<Target: PostTarget>(
        _ value: Target.Value, through target: Target, order: UInt64
    ) where Target.Value: Sendable {
        let onward = book { entries in
            Self.drop(whatWaitsFor: target.lent, from: &entries)
            entries.append(PartPost(target: target, value: (order, value)))
        }
        onward?.post(value, through: target, order: order)
    }

    /// Drops what waits for `part` and for every part of it - back to the last entry of a whole it is shown a part
    /// of, or the last change of a part not shown to be one of its own, which may be its whole by other steps: what
    /// reads what was posted before it is owed it, and a value posted since replaces none of that.
    private static func drop(whatWaitsFor part: PartPath?, from entries: inout [any PostEntry]) {
        let reader = entries.lastIndex { entry in
            !PartPath.covers(part, entry.part) && (PartPath.covers(entry.part, part) || entry.reads)
        }
        let first = reader.map { $0 + 1 } ?? 0

        entries = Array(entries[..<first]) + entries[first...].filter { !PartPath.covers(part, $0.part) }
    }

    /// Queues a change after whatever waits - on the last entry where it is this part's, so a loop's changes are one
    /// write.
    func post<Target: PostTarget>(
        _ transform: @escaping @Sendable (Target.Value) -> Target.Value, through target: Target
    ) where Target.Value: Sendable {
        post(transform, through: target, order: Self.posted.add(1, ordering: .relaxed).newValue)
    }

    private func post<Target: PostTarget>(
        _ transform: @escaping @Sendable (Target.Value) -> Target.Value, through target: Target, order: UInt64
    ) where Target.Value: Sendable {
        let onward = book { entries in
            if var last = entries.last as? PartPost<Target>, last.part == target.lent {
                last.transforms.append((order, transform))
                entries[entries.count - 1] = last
            } else {
                entries.append(PartPost(target: target, transforms: [(order, transform)]))
            }
        }
        onward?.post(transform, through: target, order: order)
    }

    /// Records a post, and books the job where none is booked - or answers the mailroom this one's posts go to.
    private func book(_ post: (inout [any PostEntry]) -> Void) -> Mailroom? {
        let (onward, first) = waiting.withLock { waiting -> (Mailroom?, Bool) in
            if let onward = waiting.forwarded { return (onward, false) }

            post(&waiting.entries)
            defer { waiting.booked = true }
            return (nil, !waiting.booked)
        }

        if first {
            libraryTask { self.write() }
        }
        return onward
    }

    /// Takes what waited in a mailroom given up for this one: every step of every entry, in the order posted, a value
    /// replacing what waits before it for its part as a post does.
    private func take(_ moved: [any PostEntry]) {
        let (onward, first) = waiting.withLock { waiting -> (Mailroom?, Bool) in
            if let onward = waiting.forwarded { return (onward, false) }

            var merged: [any PostEntry] = []
            for step in (waiting.entries + moved).flatMap(\.steps).sorted(by: { $0.order < $1.order }) {
                if step.replaces { Self.drop(whatWaitsFor: step.part, from: &merged) }
                merged.append(step)
            }
            waiting.entries = merged
            defer { waiting.booked = true }
            return (nil, !waiting.booked)
        }

        if let onward { return onward.take(moved) }
        if first {
            libraryTask { self.write() }
        }
    }

    /// The job: what waits, taken whole and written entry by entry in the order posted.
    @MainActor
    private func write() {
        let taken = waiting.withLock { waiting in
            defer { (waiting.entries, waiting.booked) = ([], false) }
            return waiting.entries
        }

        for entry in taken { entry.land() }
    }
}
