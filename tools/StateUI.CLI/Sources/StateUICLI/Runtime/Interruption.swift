// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Dispatch
import Foundation
import Synchronization
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif os(Windows)
import WinSDK
#endif

/// The terminal's interrupt - Ctrl+C, the tool asked to end (SIGTERM), its terminal closed (SIGHUP): the first cancels
/// the command's work, which stops what it started; the second ends the tool at once.
/// Design: docs/design/tooling/command-line.md#an-interrupt
enum Interruption {
    private static let count = Mutex(0)
    private static let work = Mutex<Task<Void, any Error>?>(nil)

    /// Runs `body` as the command's work; an interrupted command ends with status 130 once its work has stopped.
    static func run(_ body: sending @escaping () async throws -> Void) async throws {
        let task = Task { try await body() }
        work.withLock { $0 = task }
        #if os(Windows)
        listen()
        #else
        let signals = listen()
        defer { for each in signals { each.cancel() } }
        #endif
        // Whatever the work ends with once interrupted - a service's lost client among it - the interrupt is said.
        do {
            try await task.value
        } catch where task.isCancelled {
        }
        if task.isCancelled {
            StandardOutput.diagnose("stateui: interrupted")
            throw ExitCode(ExitStatus.interrupted)
        }
    }

    private static func interrupted() {
        let times = count.withLock { count in
            count += 1
            return count
        }
        if times == 1 {
            work.withLock { $0?.cancel() }
        } else {
            exit(ExitStatus.interrupted)
        }
    }

    #if os(Windows)
    private static func listen() {
        SetConsoleCtrlHandler({ kind in
            guard kind == DWORD(CTRL_C_EVENT) || kind == DWORD(CTRL_BREAK_EVENT) else { return false }
            Interruption.interrupted()
            return true
        }, true)
    }
    #else
    /// The interrupts, heard while the sources returned live.
    private static func listen() -> [any DispatchSourceSignal] {
        let queue = DispatchQueue(label: "stateui interrupt")
        return [SIGINT, SIGTERM, SIGHUP].map { number in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: queue)
            source.setEventHandler { interrupted() }
            source.resume()
            return source
        }
    }
    #endif
}
