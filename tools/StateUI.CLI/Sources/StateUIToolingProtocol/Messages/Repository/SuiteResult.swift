// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a suite of the repository's own came to, phase by phase: its tests, then each record checked after them.
public struct SuiteResult: Codable, Equatable, Sendable {
    /// The outcome of a phase or a whole suite.
    public enum Status: String, Codable, Sendable {
        /// The phase completed successfully.
        case passed
        /// The runner explicitly skipped the phase.
        case skipped
        /// The phase failed or its result was missing.
        case failed
    }

    /// One phase of a run.
    public struct Phase: Codable, Equatable, Sendable {
        /// The phase name or selected test ID.
        public var name: String
        /// The outcome reported for this phase.
        public var status: Status

        /// A named phase with its reported outcome.
        public init(name: String, status: Status) {
            self.name = name
            self.status = status
        }

        /// A phase whose runner reports only success or failure.
        public init(name: String, passed: Bool) {
            self.init(name: name, status: passed ? .passed : .failed)
        }
    }

    /// The suite: `host:appkit`.
    public var suite: String
    public var phases: [Phase]
    /// What a build of the suite alone made, to run elsewhere, as a file URI: Android's test APK and its identity.
    public var artifactUri: String?
    /// Test inventory format for a selected run.
    public var schemaVersion: Int?
    /// The requested selectors.
    public var selectors: [String]?
    /// Exact IDs resolved before executing a selection.
    public var selected: [String]?

    /// A failure takes precedence. A nonempty suite of only skipped phases is skipped.
    public var status: Status {
        if phases.contains(where: { $0.status == .failed }) { return .failed }
        return phases.isEmpty || phases.contains(where: { $0.status == .passed }) ? .passed : .skipped
    }

    /// Whether the run completed without a failed phase.
    public var passed: Bool { status != .failed }

    /// Suite `suite`'s phases, and what its build alone made.
    public init(suite: String, phases: [Phase], artifactUri: String? = nil) {
        self.suite = suite
        self.phases = phases
        self.artifactUri = artifactUri
    }
}
