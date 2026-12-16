// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import ArgumentParser
import Foundation
import StateUITooling
import StateUIToolingProtocol

/// `stateui repo`: the StateUI checkout's own work - its suites.
struct RepoCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "repo", abstract: "Works on a StateUI checkout itself.", subcommands: [Test.self, Conformance.self, API.self, Docs.self, Explain.self, Samples.self, WebSize.self, Integration.self, Distribution.self])

    /// `stateui repo test --suite host:<host>`, `stateui repo test --plan portable | native [--suite <id>]`.
    struct Test: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Runs a test suite or plan from this checkout’s stateui-tests.json.")

        @Option(help: "The suite ID in this checkout.")
        var suite: String?

        @Option(help: "Run the checkout’s portable or native plan.")
        var plan: PlanKind?

        @Option(help: "host:uikit's simulator, by name or UDID - the booted one, else an iPhone, when left out; host:android's device or emulator; host:gtk's or host:winui's guest, on a Mac; with --plan, a guest or a machine paired runs the plan.")
        var device: String?

        @Flag(help: "host:android: build the test APK alone, with its identity, and say its folder - to run elsewhere with --artifact; never with --plan.")
        var buildOnly = false

        @Option(help: "host:android with --build-only: the architecture the test APK is built for, arm64 or x86_64.")
        var architecture: Architecture?

        @Option(help: "host:android: run the test APK a --build-only made, from its folder, instead of building one.")
        var artifact: String?

        @Option(help: "Comma-separated names in one suite: Class, Class/test, a package test module, or a host conformance family.")
        var filter: String?

        @Option(help: "Build a local SwiftPM suite in debug or release mode.")
        var configuration: BuildConfiguration?

        @Flag(help: "Run a local SwiftPM suite with Thread Sanitizer in a separate build folder.")
        var threadSanitizer = false

        @Flag(help: "List plans and suites, or expand one package suite to its test IDs.")
        var list = false

        @Option(name: .customLong("test-id"), help: "Run an exact package test ID from --list.")
        var testID: String?

        @OptionGroup var output: OutputOptions

        func validate() throws {
            if configuration != nil || threadSanitizer {
                guard let suite, plan == nil, device == nil, !list, !suite.hasPrefix("host:"),
                      !buildOnly, architecture == nil, artifact == nil else {
                    throw ValidationError("Build options require --suite alone for a local SwiftPM package.")
                }
            }
            guard !(list && (plan != nil || filter != nil || testID != nil || device != nil || buildOnly || artifact != nil || architecture != nil)),
                  !(testID != nil && filter != nil) else { throw ValidationError("Choose a list, a filter, or a test ID.") }
            guard list || plan != nil || suite != nil else { throw ValidationError("Name a --suite, or a --plan.") }
            if plan != nil, testID != nil || filter != nil || buildOnly || architecture != nil || artifact != nil {
                throw ValidationError("--filter, --build-only, --architecture and --artifact are a suite's: run it with --suite alone, without --plan.")
            }
        }

        func run() async throws {
            let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            if list {
                if let suite {
                    try await output.answer({
                        try await ToolingService().repositoryCases(suite, in: here, reporter: BuildOptions.terminal)
                    }) { ($0.tests ?? []).map(\.id).joined(separator: "\n") }
                } else {
                    try await output.answer({ try ToolingService().testPlans(in: here) }) { plans in
                        plans.keys.sorted().map { "\($0): \(plans[$0, default: []].joined(separator: ", "))" }.joined(separator: "\n")
                    }
                }
                return
            }
            var passed = true
            try await output.answer({
                let ran = if let plan {
                    try await ToolingService().runPlan(plan, only: suite, device: device, in: here, reporter: BuildOptions.terminal)
                } else {
                    try await ToolingService().testSuite(
                        suite ?? "", filter: filter, device: device, buildOnly: buildOnly, architecture: architecture,
                        artifact: artifact.map { URL(fileURLWithPath: $0) }, testID: testID,
                        configuration: configuration, threadSanitizer: threadSanitizer, in: here, reporter: BuildOptions.terminal)
                }
                passed = ran.passed
                return ran
            }) { (ran: SuiteResult) in
                (ran.phases.map { "\($0.passed ? "passed" : "FAILED")  \($0.name)" }
                    + (ran.artifactUri.map { ["built   \((try? FileURI.url($0).path) ?? $0)"] } ?? [])).joined(separator: "\n")
            }
            if !passed { throw ExitCode(ExitStatus.of(ToolingError(.toolFailed, "the suite failed"))) }
        }
    }

    /// `stateui repo conformance`: the hosts' conformance verdicts.
    struct Conformance: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Works on the hosts' conformance verdicts.", subcommands: [Status.self, Run.self])

        /// `stateui repo conformance status [--host <host>]`.
        struct Status: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Says where each host's conformance verdicts stand: fresh, stale, missing or unreadable, family by family.")

            @Option(help: "The host; every host where left out.")
            var host: HostFamily?

            @OptionGroup var output: OutputOptions

            func run() async throws {
                let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                try await output.answer({
                    try await ToolingService().conformanceStatus(of: host.map { [$0] } ?? [], in: here, reporter: BuildOptions.terminal)
                }) { (statuses: [ConformanceStatus]) in
                    statuses.map { status in
                        let behind = status.stale.map { "\($0.name) (\($0.status.rawValue), at \($0.files.compactMap(\.revision).joined(separator: " ")), owes \($0.revision))" }
                        return "\(status.host.rawValue): \(status.families.count - behind.count) of \(status.families.count) fresh"
                            + (behind.isEmpty ? "" : "\n  " + behind.joined(separator: "\n  "))
                    }.joined(separator: "\n")
                }
            }
        }
    
        /// `stateui repo conformance run --host <host>... (--changed | --family <name>... | --all) [--record]`.
        struct Run: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Runs the hosts' conformance families whole, the hosts at once - the stale ones, the ones named or every one - holding their verdicts to the marks, or recording them and rendering the dictionary.")

            @Option(help: "A host; one option a host.")
            var host: [HostFamily]

            @Flag(help: "The families whose verdicts stand at another revision, or at none.")
            var changed = false

            @Option(help: "A family, by name; one option a family.")
            var family: [String] = []

            @Flag(help: "Every family.")
            var all = false

            @Flag(help: "Write the verdicts into lib/StateUI/exports/marks and render the control dictionary and the platform contract from them, instead of holding them.")
            var record = false

            @Option(help: "UIKit's simulator, Android's device or emulator, or the machine a host this one works on another runs on - a guest, a machine paired - by name or id; one option a device.")
            var device: [String] = []

            @OptionGroup var output: OutputOptions

            func validate() throws {
                guard !host.isEmpty else { throw ValidationError("Name a host: --host <host>.") }
                guard [changed, !family.isEmpty, all].filter({ $0 }).count == 1 else {
                    throw ValidationError("Name exactly one of --changed, --family or --all.")
                }
            }

            func run() async throws {
                let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                let selection: ConformanceSelection = changed ? .changed : all ? .all : .families(family)
                var passed = true
                try await output.answer({
                    let ran = try await ToolingService().runConformance(
                        host, selection: selection, record: record, devices: device, in: here, reporter: BuildOptions.terminal)
                    passed = ran.passed
                    return ran
                }) { (ran: SuiteResult) in
                    ran.phases.map { "\($0.passed ? "passed" : "FAILED")  \($0.name)" }.joined(separator: "\n")
                }
                if !passed { throw ExitCode(ExitStatus.of(ToolingError(.toolFailed, "the run failed"))) }
            }
        }
    }

    /// `stateui repo api check | record [--host <host>]`.
    struct API: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "api", abstract: "Holds the public API to lib/StateUI/exports/api, or records it.", subcommands: [Check.self, Record.self])

        struct Check: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Holds the library's public API to its records - with --host, the host's facade, backends and testing module, after the host's suite.")
            @OptionGroup var options: Options
            func run() async throws { try await options.answer(record: false) }
        }

        struct Record: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Writes the library's public API into its records - with --host, the host's facade, backends and testing module, after the host's suite.")
            @OptionGroup var options: Options
            func run() async throws { try await options.answer(record: true) }
        }

        struct Options: ParsableArguments {
            @Option(help: "The host whose modules' records are meant; the library's when left out.")
            var host: HostFamily?

            @Option(help: "UIKit's simulator or Android's device or emulator, by name or id.")
            var device: String?

            @OptionGroup var output: OutputOptions

            func answer(record: Bool) async throws {
                let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                var passed = true
                try await output.answer({
                    let ran = try await ToolingService().apiRecords(host: host, record: record, device: device, in: here, reporter: BuildOptions.terminal)
                    passed = ran.passed
                    return ran
                }) { (ran: SuiteResult) in
                    ran.phases.map { "\($0.passed ? "passed" : "FAILED")  \($0.name)" }.joined(separator: "\n")
                }
                if !passed { throw ExitCode(ExitStatus.of(ToolingError(.toolFailed, "the records do not hold"))) }
            }
        }
    }

    /// `stateui repo docs check | update`.
    struct Docs: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Holds the control dictionary and the platform contract to the marks, or renders them.", subcommands: [Check.self, Update.self])
        struct Check: AsyncParsableCommand {
            static let configuration = CommandConfiguration(abstract: "Holds docs/controls and docs/platform-contract.md to the marks.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await RepoCommand.handbook(samples: false, update: false, output) }
        }
        struct Update: AsyncParsableCommand {
            static let configuration = CommandConfiguration(abstract: "Renders docs/controls and docs/platform-contract.md from the marks.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await RepoCommand.handbook(samples: false, update: true, output) }
        }
    }

    /// `stateui repo samples check | update`.
    struct Samples: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Holds the Gallery's listings and the handbook's to the code they are cut from, or writes them.", subcommands: [Check.self, Update.self])
        struct Check: AsyncParsableCommand {
            static let configuration = CommandConfiguration(abstract: "Holds the listings to their code, every sample's review standing, every listing compiling.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await RepoCommand.handbook(samples: true, update: false, output) }
        }
        struct Update: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Writes the listings and records the review - only once each changed sample's notes and its listings' comments were read against the change.")
            @OptionGroup var output: OutputOptions
            func run() async throws { try await RepoCommand.handbook(samples: true, update: true, output) }
        }
    }

    /// Runs one of the handbook's own outputs' checks or updates, its phase said.
    static func handbook(samples: Bool, update: Bool, _ output: OutputOptions) async throws {
        let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        var passed = true
        try await output.answer({
            let ran = try await ToolingService().handbook(samples: samples, update: update, in: here, reporter: BuildOptions.terminal)
            passed = ran.passed
            return ran
        }) { (ran: SuiteResult) in
            ran.phases.map { "\($0.passed ? "passed" : "FAILED")  \($0.name)" }.joined(separator: "\n")
        }
        if !passed { throw ExitCode(ExitStatus.of(ToolingError(.toolFailed, "they do not hold"))) }
    }

    /// `stateui repo web-size check [--application <name>]`.
    struct WebSize: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "web-size", abstract: "Holds each application's release Web module within its size budget.", subcommands: [Check.self])
        struct Check: AsyncParsableCommand {
            static let configuration = CommandConfiguration(
                abstract: "Builds each application's release Web module - or the one named - and holds it, gzipped, within its budget.")
            @Option(help: "The application, HelloWorld or Gallery; each when left out.")
            var application: String?
            @OptionGroup var output: OutputOptions
            func run() async throws {
                let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                var passed = true
                try await output.answer({
                    let ran = try await ToolingService().checkWebSizes(application: application, in: here, reporter: BuildOptions.terminal)
                    passed = ran.passed
                    return ran
                }) { (ran: SuiteResult) in
                    ran.phases.map { "\($0.passed ? "passed" : "FAILED")  \($0.name)" }.joined(separator: "\n")
                }
                if !passed { throw ExitCode(ExitStatus.of(ToolingError(.toolFailed, "a module is over its budget"))) }
            }
        }
    }
}
extension PlanKind: ExpressibleByArgument {}
