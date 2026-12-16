// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The host whose suites are asked for, and the folder that holds them: `tests/discover`'s parameters - no host,
/// every suite as plain Swift.
public struct TestDiscoveryQuery: Codable, Equatable, Sendable {
    public var host: HostFamily?
    /// The folder, as a file URI: the connection's own where left out.
    public var folderUri: String?

    /// A package to expand to its tests.
    public var suite: String?

    /// The suites of `folderUri` for `host`.
    public init(host: HostFamily?, folderUri: String? = nil) {
        self.host = host
        self.folderUri = folderUri
    }
}

/// One suite a folder holds, and how it runs.
public struct TestSuiteDescription: Codable, Equatable, Sendable {
    /// A package's own tests, by `swift test`; or a host's suite, as `stateui repo test` runs it.
    public enum Kind: String, Codable, Sendable {
        case package, host
    }

    /// What names it: the package's path from the folder - `apps/Gallery` - the folder's own name for its root.
    public var id: String
    public var detail: String
    public var kind: Kind
    /// The package, as a file URI.
    public var packageUri: String
    /// The host it runs as: a host's suite's, or AppKit's for an application built as an AppKit head.
    public var host: HostFamily?
    /// Whether it runs on a device - an Android device, a simulator for UIKit, a Mac's guest for GTK and WinUI - named
    /// when it runs.
    public var onDevice: Bool

    /// Suite `id` of `packageUri`.
    public init(id: String, detail: String, kind: Kind, packageUri: String, host: HostFamily? = nil, onDevice: Bool = false) {
        self.id = id
        self.detail = detail
        self.kind = kind
        self.packageUri = packageUri
        self.host = host
        self.onDevice = onDevice
    }
}

/// The suites a folder holds for a host, in the order they are best run: `tests/discover`'s result.
public struct TestSuiteList: Codable, Equatable, Sendable {
    public var host: HostFamily?
    public var suites: [TestSuiteDescription]

    /// Individual tests when a suite was expanded.
    public var tests: [TestEntry]?

    /// `host`'s `suites`.
    public init(host: HostFamily?, suites: [TestSuiteDescription]) {
        self.host = host
        self.suites = suites
    }
}

/// One suite to run: `tests/run`'s parameters.
public struct TestRunRequest: Codable, Equatable, Sendable {
    /// The suite's id, as `tests/discover` gave it.
    public var suite: String
    public var host: HostFamily?
    /// A suite on a device: its device, simulator, emulator or guest.
    public var device: String?
    public var folderUri: String?
    /// Only the tests whose names this matches, as `swift test --filter` takes it.
    public var filter: String?
    /// Exact names, independently resolved against the package.
    public var selectors: [String]?
    /// Opaque test identifiers returned by discovery.
    public var ids: [String]?

    /// Suite `suite` of `folderUri` for `host`, on `device` where it runs on one, `filter`ed where given.
    public init(suite: String, host: HostFamily?, device: String? = nil, folderUri: String? = nil, filter: String? = nil) {
        self.suite = suite
        self.host = host
        self.device = device
        self.folderUri = folderUri
        self.filter = filter
    }
}

/// One test offered by a package or project runner.
public struct TestEntry: Codable, Equatable, Sendable {
    /// Stable identifier in this suite.
    public let id: String
    /// Reader-facing name.
    public let name: String
    /// Names that select this test, including its groups.
    public let selectors: [String]

    /// A test and its exact selection names.
    public init(id: String, name: String, selectors: [String]) {
        self.id = id
        self.name = name
        self.selectors = selectors
    }
}
