// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A clock a test winds by hand. The window it is given stands at the clock's time: a movement begun in it travels
/// only as the test advances the clock, so a test stops half-way, reads, interrupts and goes on, with no waiting.
///
///     let clock = TestClock()
///     let window = try await TestWindow(clock: clock) { PanelPage() }
///
///     try window.element("panel.open").send(.activate)
///     try await clock.advance(by: .milliseconds(150))
///     // Half-way through a movement of 300 milliseconds.
///
/// The same clock advances StateUI debounce intervals and tickers started by the window. An application's own sleeps use their original clock.
/// One clock winds one window at a time.
@MainActor
public final class TestClock {
    /// The time the window's frames run at, which the driver reads.
    /// Design: docs/design/host/testing.md#a-clock-wound-by-hand
    let source = StateUIHost.DriverClock()

    /// The window this clock winds; a closed one is wound no more.
    weak var window: TestWindow?

    private struct Delay {
        let id: Int
        let deadline: Duration
        let continuation: CheckedContinuation<Void, any Error>
    }

    private var nextID = 0
    private var delays: [Delay] = []

    /// The sleepers woken that have yet to run again: counted as each is woken, lowered first thing as it runs, so
    /// a flush tells a wake still landing from nothing to wait for.
    /// Design: docs/design/host/testing.md#a-wake-still-landing
    var wakesPending = 0

    func sleep(for duration: Duration) async throws {
        if duration <= .zero { return }
        nextID += 1
        let id = nextID
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            do {
                try await withCheckedThrowingContinuation { continuation in
                    let delay = Delay(id: id, deadline: now + duration, continuation: continuation)
                    let index = delays.firstIndex { $0.deadline > delay.deadline } ?? delays.endIndex
                    delays.insert(delay, at: index)
                }
            } catch {
                wakesPending -= 1
                throw error
            }
            wakesPending -= 1
        } onCancel: {
            Task { @MainActor in
                if let index = self.delays.firstIndex(where: { $0.id == id }) {
                    self.wake(self.delays.remove(at: index), throwing: CancellationError())
                }
            }
        }
    }

    /// Wakes `delay`'s sleeper, with `error` where its sleep is cut short.
    private func wake(_ delay: Delay, throwing error: (any Error)? = nil) {
        wakesPending += 1
        if let error { delay.continuation.resume(throwing: error) } else { delay.continuation.resume() }
    }

    func cancelDelays() {
        let pending = delays
        delays.removeAll()
        for delay in pending { wake(delay, throwing: CancellationError()) }
    }

    /// A clock at nought, winding no window yet.
    public init() {}

    /// How far the clock has been advanced.
    public private(set) var now: Duration = .zero

    private func setTime(_ time: Duration) {
        now = time
        source.now = Self.milliseconds(time)
    }

    /// Advances the clock by `duration`, a display frame at every `step` and a last, shorter one for what is left:
    /// each frame moves what is under way to its time and runs the work that came ready.
    /// Input already sent is processed first. A debounce expires at its deadline even between frames.
    ///
    ///     try await clock.advance(by: .milliseconds(250))
    ///
    /// - Parameters:
    ///   - duration: how far to advance; nought advances nothing.
    ///   - step: the time between two frames.
    /// - Throws: `TestFailure` where `duration` is negative or `step` is not positive, and where the clock winds no
    ///   open window.
    public func advance(by duration: Duration, step: Duration = .milliseconds(10)) async throws {
        guard duration >= .zero else {
            throw TestFailure(description: "a clock is never wound back: it was advanced by \(duration)")
        }
        guard step > .zero else {
            throw TestFailure(description: "a clock advances by steps longer than nothing: its step was \(step)")
        }
        guard let window, window.isOpen else {
            throw TestFailure(description: "the clock winds no open window: nothing stands at its time")
        }

        guard duration > .zero else { return }
        try await window.flush()
        let end = now + duration
        while now < end {
            let frame = min(now + step, end)
            while let first = delays.first, first.deadline <= frame {
                setTime(first.deadline)
                wake(delays.removeFirst())
                try await window.flush()
            }
            setTime(frame)
            try await window.frame()
        }
    }

    /// A length of time as the frames count it.
    private static func milliseconds(_ length: Duration) -> Double {
        Double(length.components.seconds) * 1_000 + Double(length.components.attoseconds) / 1e15
    }
}
