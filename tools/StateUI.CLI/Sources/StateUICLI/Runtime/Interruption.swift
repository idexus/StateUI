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

    /// Runs `body` as the command's work, once the interrupts are heard; an interrupted command ends with status 130
    /// once its work has stopped.
    /// Design: docs/design/tooling/command-line.md#an-interrupt
    static func run(_ body: sending @escaping () async throws -> Void) async throws {
        // Heard before the work starts: an interrupt that follows the work's first answer finds them standing.
        #if os(Windows)
        listen()
        #else
        let signals = listen()
        defer { for each in signals { each.cancel() } }
        #endif
        let task = Task { try await body() }
        // An interrupt heard before the work stood cancels it as it starts.
        let early = work.withLock { work in
            work = task
            return count.withLock { $0 } > 0
        }
        if early { task.cancel() }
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
