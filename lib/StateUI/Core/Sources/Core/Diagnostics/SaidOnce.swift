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
        var hear: (@Sendable (Complaint) -> Void)?
        var host: (@Sendable (Complaint) -> Void)?
        var told: (@Sendable () -> Void)?
    }

    private let held = Mutex(Held())
    private let cap: Int

    init(cap: Int) {
        self.cap = cap
    }

    /// Sends what is said to `hear`, or to the host's log where nil, or to the standard output where neither.
    func route(_ hear: (@Sendable (Complaint) -> Void)?) {
        held.withLock { $0.hear = hear }
    }

    /// Sends what the application routes nowhere to `host` - the host's log - or to the standard output where nil.
    func routeByDefault(_ host: (@Sendable (Complaint) -> Void)?) {
        held.withLock { $0.host = host }
    }

    /// Tells `told` whenever something new is said - how an inspector learns of it.
    func onSaid(_ told: (@Sendable () -> Void)?) {
        held.withLock { $0.told = told }
    }

    /// Everything said, in the order it was.
    var everySaid: [String] { held.withLock { $0.order } }

    /// Says `message` under `code`, unless the same words were said before: one code is said with many words, so
    /// the words are what is said once.
    func say(_ message: String, code: Complaint.Code? = nil) {
        typealias Hear = @Sendable (Complaint) -> Void
        typealias Saying = (complaint: Complaint, hear: Hear?, told: (@Sendable () -> Void)?)
        let said: Saying? = held.withLock { held in
            guard !held.said.contains(message) else { return nil }
            let complaint: Complaint
            if held.said.count < cap {
                held.said.insert(message)
                complaint = Complaint(code: code, message: message)
            } else {
                // Past the cap, the cap is said once and nothing after it.
                guard !held.full else { return nil }
                held.full = true
                complaint = Complaint(
                    code: nil, message: "more than \(cap) different complaints were said; the rest are not said")
            }
            held.order.append(complaint.message)
            let hear: Hear? = held.hear ?? held.host
            return (complaint, hear, held.told)
        }
        guard let said else { return }

        // Outside the hold, and outside every run: what hears it is somebody else's, and a run refused is not its.
        HandlerRun.$current.withValue(nil) {
            if let hear = said.hear { hear(said.complaint) } else { print("StateUI: \(said.complaint)") }
        }
        said.told?()
    }

    func said(_ words: String) -> Bool {
        held.withLock { $0.said.contains { $0.contains(words) } }
    }
}
