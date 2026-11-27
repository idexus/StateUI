// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The rate of a reading of what a view shows: taken on the display's frames, by the display's time, at most as
// often as its author chose.
// Design: docs/design/core/channels.md#a-reading-of-what-a-view-shows

/// The window of one reading - held by the reading, known weakly by the board while a reading is booked.
@MainActor
final class ReadingBooking {
    /// The earliest frame this reading may be taken again, in the display clock's milliseconds.
    private var next: Double?

    /// The frame a reading is booked for - the end of the window a sample came inside - or nil for none.
    private(set) var booked: Double?

    /// The shortest time between readings, in milliseconds; nought is every frame.
    let window: Int

    /// Takes the reading. Replaced on every render: the closure holds that render's
    /// bindings.
    var take: @MainActor () -> Void

    /// A reading at a rate, and what one reading does.
    init(window: Int, take: @escaping @MainActor () -> Void) {
        self.window = window
        self.take = take
    }

    /// What the frame at `now` should do about a sample that changed, with the bookkeeping.
    func due(at now: Double) -> Due {
        if booked != nil { return .waiting }

        guard let next, now < next else {
            self.next = now + Double(max(0, window))
            return .now
        }

        booked = next
        return .waitUntil(next)
    }

    /// Takes the booked reading on the first frame at or past its time; answers whether it was taken.
    func takeBooked(at now: Double) -> Bool {
        guard let booked, now >= booked else { return false }

        self.booked = nil
        next = now + Double(max(0, window))
        take()
        return true
    }

    /// What a frame should do about a reading.
    enum Due: Equatable {
        /// Take it now. The window starts again from this frame.
        case now

        /// Take it on the first frame at or past this time - nobody is waiting for it yet.
        case waitUntil(Double)

        /// Do nothing: a reading is already booked and will cover this frame
        /// too.
        case waiting
    }
}

/// One reading, as the value it reads knows it: weakly.
@MainActor
final class WeakReadingBooking {
    weak var sampling: ReadingBooking?

    init(_ sampling: ReadingBooking) { self.sampling = sampling }
}
