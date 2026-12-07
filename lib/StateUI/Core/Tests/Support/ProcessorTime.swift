// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(Windows)
import WinSDK
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// What a piece of work costs the processor, for a test holding it under a line: the time this thread ran, not the
/// time that passed - a busy machine keeps a thread waiting, and a wall clock counts the wait.
enum ProcessorTime {
    /// The least of `tries` runs of `work`, in this thread's processor time: one run may be the unlucky one.
    static func least(of tries: Int = 5, _ work: () throws -> Void) rethrows -> Duration {
        var least: Duration?
        for _ in 0..<tries {
            let started = spent
            try work()
            let took = spent - started
            least = least.map { min($0, took) } ?? took
        }
        return least ?? .zero
    }

    /// The processor time this thread has run so far.
    static var spent: Duration {
        #if os(Windows)
        var (created, exited, kernel, user) = (FILETIME(), FILETIME(), FILETIME(), FILETIME())
        GetThreadTimes(GetCurrentThread(), &created, &exited, &kernel, &user)
        func ticks(_ time: FILETIME) -> Int64 { Int64(time.dwHighDateTime) << 32 | Int64(time.dwLowDateTime) }
        return .nanoseconds((ticks(kernel) + ticks(user)) * 100)
        #else
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return .seconds(Int64(time.tv_sec)) + .nanoseconds(Int64(time.tv_nsec))
        #endif
    }
}
