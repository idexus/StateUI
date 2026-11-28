// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an engine follows: a state's storage, asked how many times it was written -
/// this side's and the host's, equal bytes included.
@MainActor
protocol EngineWatch: AnyObject {
    /// How many times the state has been written.
    var stamp: Int { get }

    /// How many of those writes were the host's reports.
    var reports: Int { get }
}
