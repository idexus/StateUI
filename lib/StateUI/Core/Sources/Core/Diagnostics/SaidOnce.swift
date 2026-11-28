// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// What has been said already, so nothing is said twice - from any thread, up to `cap` things.
final class SaidOnce: Sendable {
    static let shared = SaidOnce(cap: 1000)

    private struct Held {
        var said: Set<String> = []
        var order: [String] = []
        var full = false
        var hear: (@Sendable (String) -> Void)?
        var host: (@Sendable (String) -> Void)?
        var told: (@Sendable () -> Void)?
    }

    private let held = Mutex(Held())
    private let cap: Int

    init(cap: Int) {
        self.cap = cap
    }

    /// Sends what is said to `hear`, or to the host's log where nil, or to the standard output where neither.
    func route(_ hear: (@Sendable (String) -> Void)?) {
        held.withLock { $0.hear = hear }
    }

    /// Sends what the application routes nowhere to `host` - the host's log - or to the standard output where nil.
    func routeByDefault(_ host: (@Sendable (String) -> Void)?) {
        held.withLock { $0.host = host }
    }

    /// Tells `told` whenever something new is said - how an inspector learns of it.
    func onSaid(_ told: (@Sendable () -> Void)?) {
        held.withLock { $0.told = told }
    }

    /// Everything said, in the order it was.
    var everySaid: [String] { held.withLock { $0.order } }

    func say(_ message: String) {
        typealias Saying = (words: String, hear: (@Sendable (String) -> Void)?, told: (@Sendable () -> Void)?)
        typealias Hear = @Sendable (String) -> Void
        let said: Saying? = held.withLock { held in
            guard !held.said.contains(message) else { return nil }
            let words: String
            if held.said.count < cap {
                held.said.insert(message)
                words = message
            } else {
                // Past the cap, the cap is said once and nothing after it.
                guard !held.full else { return nil }
                held.full = true
                words = "more than \(cap) different complaints were said; the rest are not said"
            }
            held.order.append(words)
            let hear: Hear? = held.hear ?? held.host
            return (words, hear, held.told)
        }
        guard let said else { return }

        // Outside the hold, and outside every run: what hears it is somebody else's, and a run refused is not its.
        HandlerRun.$current.withValue(nil) {
            if let hear = said.hear { hear(said.words) } else { print("StateUI: \(said.words)") }
        }
        said.told?()
    }

    func said(_ words: String) -> Bool {
        held.withLock { $0.said.contains { $0.contains(words) } }
    }
}
