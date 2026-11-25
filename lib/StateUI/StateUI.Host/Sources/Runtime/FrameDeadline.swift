// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One wake of the display cycle at a time nothing else asks a frame for, and cancellable: what a reading held
/// back by its cadence waits by, with no frame run meanwhile.
/// Design: docs/design/host/runtime.md#a-wake-at-a-time
@MainActor
final class FrameDeadline {
    /// The time it is armed for, on the display's clock; nil while it is not armed.
    private(set) var time: Double?

    private var waiting: Task<Void, Never>?
    private var act: (@MainActor () -> Void)?

    deinit { waiting?.cancel() }

    /// Arms it for `time`, `now` being the clock's time: `act` runs once, at or past it. Armed again for the
    /// same time it goes on waiting; for another, it starts over.
    func arm(at time: Double, from now: Double, _ act: @escaping @MainActor () -> Void) {
        guard self.time != time else { return }

        cancel()
        (self.time, self.act) = (time, act)
        let wait = max(0, time - now)
        waiting = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(wait))
            guard !Task.isCancelled, self?.time == time else { return }

            self?.fire()
        }
    }

    /// Its time has come: what it was armed with runs, once. A deadline not armed does nothing.
    func fire() {
        guard time != nil, let act else { return }

        cancel()
        act()
    }

    /// Lets go of what it waited for.
    func cancel() {
        waiting?.cancel()
        (waiting, time, act) = (nil, nil, nil)
    }
}
