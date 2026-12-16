// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import Synchronization

/// A quiet service can still answer a query while its operation works.
/// Design: docs/design/tooling/service.md#a-quiet-connection
final class ServiceHeartbeat: Sendable {
    enum Step { case wait, ask, close }

    private struct State {
        var last: ContinuousClock.Instant = .now
        var opened = false
        var asked = false
        var lost = false
    }

    private let state = Mutex(State())
    private let interval: Duration

    init(interval: Duration) {
        self.interval = interval
    }

    var lost: Bool { state.withLock { $0.lost } }

    func opened() {
        state.withLock { $0.opened = true }
    }

    func received(at instant: ContinuousClock.Instant = .now) {
        state.withLock {
            $0.last = instant
            $0.asked = false
        }
    }

    func step(at instant: ContinuousClock.Instant) -> Step {
        state.withLock { state in
            let silence = instant - state.last
            if silence >= interval * 4 && (!state.opened || state.asked) {
                state.lost = true
                return .close
            }
            if state.opened && !state.asked && silence >= interval {
                state.asked = true
                return .ask
            }
            return .wait
        }
    }

    func watch(socket: StreamSocket, writer: SocketWriter) async {
        let body = #"{"jsonrpc":"2.0","id":"heartbeat","method":"server/info","params":{}}"#
        let frame = Data("Content-Length: \(body.utf8.count)\r\n\r\n\(body)".utf8)
        while !Task.isCancelled {
            do { try await Task.sleep(for: interval) } catch { return }
            switch step(at: .now) {
            case .wait: continue
            case .ask: writer.write(frame)
            case .close:
                socket.close()
                return
            }
        }
    }
}
