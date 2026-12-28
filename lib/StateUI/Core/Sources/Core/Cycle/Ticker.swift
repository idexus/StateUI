// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A repeating timer as a loop that sleeps to a deadline, on the UI thread.
// Design: docs/design/core/cycle.md#the-ticker

/// A repeating timer: something to read while it counts.
///
///     @State private var ticker = Ticker(every: .seconds(1), limit: 30)
///
///     VStack {
///         Text("\((ticker.limit ?? 0) - ticker.ticks)")
///
///         Button(ticker.isRunning ? "Stop" : "Start") { ticker.isRunning ? ticker.stop() : ticker.start() }
///     }
///
/// A tick asks for a render, so a view reading `ticks` follows it with nothing
/// subscribed. Hold it in a `@State`: it ends with whoever holds it. It sleeps
/// to a deadline, so a minute of seconds is a minute.
@MainActor
public final class Ticker {
    /// What a tick runs. It runs on `@MainActor`, so it may read and write `@State`;
    /// it may await; the next tick waits for it to end and keeps the interval's
    /// beat - an interval after its end where it overran a whole one.
    public typealias Tick = @MainActor () async -> Void

    private var storedTick: Tick?

    /// Which run the loop belongs to: a loop waking with an old number returns.
    private var run = 0

    /// How long between ticks; written while running, it applies from the next tick.
    /// The loop sleeps a millisecond at least, whatever it says.
    @State public var interval: Duration

    /// How many ticks to run for, or nil to go on until stopped. A countdown is
    /// this and `ticks`: `limit - ticks` is what is left.
    ///
    /// One is a DELAY that runs `onTick` once - and, with a tick that starts it
    /// again when its work is done, a poll that can never overlap itself
    /// however long the work takes. Written while running, it is read at the
    /// next tick, as `interval` is.
    @State public var limit: Int?

    /// What each tick runs, or nil for a ticker that is only read.
    ///
    /// Set it after construction when the closure needs something the
    /// initializer cannot see - a view's `@State`, or the ticker itself, both
    /// of which are still being initialized while the initializer runs:
    ///
    ///     @State private var poll = Ticker(every: .seconds(5), limit: 1)
    ///
    ///     VStack { … }
    ///         .onCreated {
    ///             poll.onTick = { status = await Server.check() }
    ///             poll.start()
    ///         }
    ///
    /// A `Tick` does not throw, so anything that can has to be handled inside
    /// it - `try?`, or a `do`/`catch` that writes the failure into state.
    ///
    /// A closure reaching the view's state holds it, this ticker among it: set
    /// it to nil beside `stop()` in the view's `.onDestroying`.
    public var onTick: Tick? {
        get { storedTick }
        set { storedTick = newValue }
    }

    /// How many ticks have happened since the last `reset()`.
    ///
    /// Read it and the interface follows: each property is a state of its own,
    /// so a tick rebuilds the views that read the count and leaves the rest of
    /// the tree alone.
    public private(set) var ticks: Int {
        get { _ticks }
        set { _ticks = newValue }
    }

    @State private var _ticks = 0

    /// Whether another tick is coming. `start()` and `stop()` are what change
    /// it.
    ///
    /// It says nothing about a tick already RUNNING: the last tick of a
    /// countdown - the one tick of a delay included - clears this before
    /// running its closure, which is what lets that closure start the next
    /// round. So a false here means "nothing further is scheduled",
    /// not "the work is over".
    public private(set) var isRunning: Bool {
        get { _isRunning }
        set { _isRunning = newValue }
    }

    @State private var _isRunning = false

    /// Whether it has counted all the way to its `limit`. Always false for a
    /// ticker with no limit.
    public var isFinished: Bool { finished }

    /// A ticker, not started.
    ///
    ///     @State private var ticker = Ticker(every: .seconds(1), limit: 30)
    ///
    ///     // Something on every tick, with nothing outside the ticker to see:
    ///     @State private var chime = Ticker(every: .seconds(60)) {
    ///         await play(.hour)
    ///     }
    ///
    /// A tick that has to reach the ticker itself - a poll that starts the next
    /// round when its work is done - sets `onTick` after construction instead,
    /// since the ticker does not exist yet while its own initializer runs.
    ///
    /// - Parameters:
    ///   - interval: how long between ticks - or, for a delay of `limit: 1`, how
    ///     long before its one tick. A millisecond is the floor.
    ///   - limit: how many ticks to run for, or nil for no end.
    ///   - onTick: what each tick runs. It may await; the next tick waits for it
    ///     to end and keeps the interval's beat - an interval after its end where
    ///     it overran a whole one.
    public init(
        every interval: Duration,
        limit: Int? = nil,
        onTick: Tick? = nil
    ) {
        _interval = State(wrappedValue: interval)
        _limit = State(wrappedValue: limit)
        storedTick = onTick
    }

    /// Starts counting, or does nothing if it is already counting or its limit is
    /// nought. Returns at once; the first tick is an interval away, and a ticker at
    /// its limit starts over from no ticks.
    public func start() {
        // Already running: not an error, and nothing to report.
        guard !isRunning else { return }

        if finished { ticks = 0 }
        guard !finished else { return }

        isRunning = true
        run += 1

        let mine = run

        let clock = WindowDiagnostics.current
        let first = (clock?.now?() ?? .now) + Ticker.usable(interval)
        libraryTask { [weak self] in
            var deadline = first
            while self?.run == mine, self?.isRunning == true {
                do {
                    if let sleep = clock?.sleep, let now = clock?.now {
                        try await sleep(now().duration(to: deadline))
                    } else {
                        try await Task.sleep(until: deadline)
                    }
                } catch {
                    if self?.run == mine { self?.stop() }
                    return
                }
                guard await self?.lap(mine) == true, let interval = self?.interval else { return }
                let length = Ticker.usable(interval)
                let now = clock?.now?() ?? .now
                deadline += length
                if deadline < now { deadline = now + length }
            }
        }
    }

    /// Stops counting, keeping the count. Starting again goes on from there.
    ///
    /// The loop notices when it wakes, so a stop during a sleep costs at most the
    /// rest of that sleep - and nothing ticks after it.
    public func stop() {
        guard isRunning else { return }

        isRunning = false
    }

    /// Stops counting and puts the count back to zero.
    public func reset() {
        isRunning = false
        ticks = 0
    }

    /// One tick of run `mine`, on the UI thread; answers whether its loop goes on.
    private func lap(_ mine: Int) async -> Bool {
        // A stop and a replaced run both end the loop. The last tick stops the ticker
        // before it runs, so the tick itself can start the next round.
        // Design: docs/design/core/cycle.md#the-ticker
        guard isRunning, run == mine else { return false }

        // A limit written down to the count while it ran ends it with no tick more.
        guard !finished else {
            isRunning = false
            return false
        }

        ticks += 1

        let last = finished
        if last { isRunning = false }

        let tick = storedTick ?? Ticker.nothing

        await tick()

        // The tick may have stopped the ticker, or started a new run.
        guard !last, isRunning, run == mine else { return false }

        return true
    }

    /// Whether the count has reached the limit.
    private var finished: Bool { limit.map { ticks >= $0 } ?? false }

    /// An interval the loop can sleep for: a millisecond at least.
    private static func usable(_ interval: Duration) -> Duration {
        max(interval, .milliseconds(1))
    }

    /// Stands in for an absent `onTick`, so one optional answers "tick" or not.
    private static let nothing: Tick = {}
}
