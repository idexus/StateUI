// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// A test window's diagnostics, inherited by the tasks started under its driver.
@_spi(Host) public final class WindowDiagnostics: Sendable {
    @TaskLocal static var current: WindowDiagnostics?

    private let messages = Mutex<[Complaint]>([])
    @MainActor private var failures: [(origin: Int?, message: String)] = []

    /// The time used by StateUI timers in this window.
    @MainActor public var now: (@MainActor @Sendable () -> ContinuousClock.Instant)?

    /// Waits on the same clock for ticks and debounced handlers.
    @MainActor public var sleep: (@MainActor @Sendable (Duration) async throws -> Void)?

    /// A separate record for a new window.
    public init() {}

    /// Records work performed by this window, including the tasks it starts.
    public func observing<T>(_ operation: () throws -> T) rethrows -> T {
        try Self.$current.withValue(self, operation: operation)
    }

    /// The first thousand complaints and a notice if any further complaints were dropped.
    public var complaints: [Complaint] { messages.withLock { $0 } }

    func record(_ complaint: Complaint) {
        messages.withLock {
            if $0.count < 1000 { $0.append(complaint) }
            else if $0.count == 1000 {
                $0.append(Complaint(code: nil, message: "The test window dropped further complaints after 1000."))
            }
        }
    }

    @MainActor func failed(_ message: String, origin: Int?) {
        failures.append((origin, message))
    }

    /// Takes only failures of runs begun after the mark, or all outstanding failures without a mark.
    @MainActor public func takeFailures(since mark: Int?) -> [String] {
        var taken: [String] = []
        failures.removeAll { failure in
            if let mark, (failure.origin ?? 0) <= mark { return false }
            taken.append(failure.message)
            return true
        }
        return taken
    }
}
