// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What handlers threw and nobody caught, each with the run it descends from: kept once a test's window asks, so
/// the window fails an act by what the runs that act began threw, and given once.
/// Design: docs/design/host/testing.md#a-handler-that-throws
struct HandlerFailures {
    private var kept: [(origin: Int, reason: String)]?

    /// Keeps what is heard from now on: nothing is kept in an application's own process, which never asks.
    mutating func keep() {
        if kept == nil { kept = [] }
    }

    /// A handler threw in a run descending from `origin`; one thrown outside every run is no act's, and not kept.
    mutating func heard(_ reason: String, from origin: Int?) {
        if let origin { kept?.append((origin, reason)) }
    }

    /// The reasons of the runs descending from one begun after `mark` - a count `HandlerRun.begun` gave - oldest
    /// first. They are forgotten, and so is what runs begun before threw: no later mark reaches back to them.
    mutating func take(since mark: Int) -> [String] {
        let taken = kept?.filter { $0.origin > mark }.map(\.reason) ?? []
        if kept != nil { kept = [] }
        return taken
    }
}
