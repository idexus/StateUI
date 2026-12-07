// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A conformance round: the families of one host or of several run whole - the stale ones, the ones named, or every
/// one - the hosts at once, their verdicts held to the marks or recorded; then, once, the control dictionary and the
/// platform contract held to the marks or rendered again. Each a phase of its own.
/// Design: docs/design/tooling/repository.md#a-conformance-run
public struct ConformanceRun: Sendable {
    private let checkout: URL
    private let environment: [String: String]
    private let permit: BuildPermit
    private let tools: ToolResolver
    private let atOnce: Int
    private let destinations: @Sendable (HostFamily) async -> [Destination]

    /// The rounds of the checkout at `checkout`, `atOnce` of a round's hosts running at a time: as many as this
    /// machine carries, unless given.
    public init(
        checkout: URL, environment: [String: String] = ProcessInfo.processInfo.environment, permit: BuildPermit = BuildPermit(),
        atOnce: Int? = nil, destinations: @escaping @Sendable (HostFamily) async -> [Destination] = HostSuite.listed
    ) {
        self.checkout = checkout
        self.environment = environment
        self.permit = permit
        self.atOnce = atOnce ?? SuitesAtOnce.here
        self.destinations = destinations
        tools = ToolResolver(environment: environment)
    }

    /// A host's part of a round.
    struct Part: Sendable {
        let host: HostFamily
        /// The host's families run where the host is worked, answering its phases; nil where every one stands fresh.
        let run: (@Sendable (BuildReporter) async throws -> [SuiteResult.Phase])?
    }

    /// The hosts of a round this machine works on another, each on a machine of its own.
    public struct Elsewhere: Sendable {
        let hosts: Set<HostFamily>
        /// Lists the other machines, once: what refuses, in the words of the reach, a name that is no machine working
        /// a host's families.
        let machines: @Sendable () async -> @Sendable (HostFamily, String) throws -> Void
        /// Runs a host's families on the machine named, answering its phases.
        let run: @Sendable (HostFamily, ConformanceSelection, Bool, String, BuildReporter) async throws -> [SuiteResult.Phase]
    }

    /// Runs the families `selection` takes of each of `hosts`, in the matrix's order - UIKit's and Android's on the
    /// device of `devices` that is theirs, a host of `elsewhere` on the machine of `devices` that works it - holding
    /// their verdicts, or writing them where `record`; then the documents, unless the one asking keeps them itself
    /// (`documents`).
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION`, before any host starts, for a family no contract
    ///   declares, a host this machine does not run, a device that is not one host's, and a host worked elsewhere
    ///   whose machine is not named.
    public func run(
        _ hosts: [HostFamily], selection: ConformanceSelection, record: Bool, devices: [String] = [], elsewhere: Elsewhere? = nil,
        documents: Bool = true, reporter: BuildReporter
    ) async throws -> SuiteResult {
        let hosts = Set(hosts).sorted()
        let away = elsewhere?.hosts ?? []
        if let foreign = hosts.first(where: { !away.contains($0) && [nil, .guest, .remote].contains(HostPlaces.place(of: $0)) }) {
            throw ToolingError(.invalidConfiguration, "This machine runs no \(foreign.folder) families: `stateui devices --host \(foreign.rawValue)` lists where they run.")
        }
        var listed: [HostFamily: [Destination]] = [:]
        for host in hosts where !away.contains(host) && HostPlaces.place(of: host) == .device { listed[host] = await destinations(host) }
        // The other machines are listed only where a name is given to tell one by.
        let refusing = devices.isEmpty ? nil : await elsewhere?.machines()
        var device = try HostDevices.assigned(devices, to: hosts, machines: away) { host, named in
            guard away.contains(host) else { return listed[host].map { (try? choice(named, of: host, from: $0)) != nil } ?? false }
            return (try? refusing?(host, named)) != nil
        }
        // A host with nothing to run needs no device and no machine: only one that runs chooses its own, and refuses
        // where it has none - which every host does unless the round takes the stale families alone.
        func settle(_ running: [HostFamily]) throws {
            for host in running {
                if away.contains(host) {
                    guard let named = device[host] else { throw Self.unnamed(host) }
                    try refusing?(host, named)
                } else if let destinations = listed[host] {
                    device[host] = try choice(device[host], of: host, from: destinations).id
                }
            }
        }
        if selection != .changed { try settle(hosts.filter(away.contains)) }
        let statuses = try await ConformanceMetadata(checkout: checkout, tools: tools, permit: permit).statuses(of: hosts, reporter: reporter)
        if case .families(let names) = selection {
            let known = Set(statuses.flatMap { $0.families.map(\.name) })
            if let unknown = names.first(where: { !known.contains($0) }) {
                throw ToolingError(.invalidConfiguration, "No conformance family \(unknown): `stateui repo conformance status` lists them.")
            }
        }
        try settle(statuses.filter { !(selection == .changed && $0.stale.isEmpty) }.map(\.host))
        let (frozen, chosen) = (listed, device)
        let suites = HostSuite(checkout: checkout, environment: environment, permit: permit, destinations: { frozen[$0] ?? [] })
        let parts = statuses.map { status in
            part(
                of: status, selection: selection, record: record, device: chosen[status.host], suites: suites,
                elsewhere: away.contains(status.host) ? elsewhere : nil)
        }
        let handbook = Handbook(checkout: checkout, tools: tools, permit: permit)
        let held: @Sendable (BuildReporter) async throws -> SuiteResult.Phase = { try await handbook.documents(update: record, reporter: $0) }
        let phases = try await Self.phases(of: parts, atOnce: atOnce, documents: documents ? held : nil, reporter: reporter)
        return SuiteResult(suite: "conformance:\(hosts.map(\.rawValue).joined(separator: ","))", phases: phases)
    }

    /// What refuses `host`, worked on another machine, where none is named: its families never run here instead.
    private static func unnamed(_ host: HostFamily) -> ToolingError {
        ToolingError(.invalidConfiguration, "\(host.folder)'s families run on another machine: name a guest or a machine paired with --device (`stateui devices --host \(host.rawValue)`).")
    }

    /// The destination `host` runs its families on: the one `named`, else its own choice.
    private func choice(_ named: String?, of host: HostFamily, from listed: [Destination]) throws -> Destination {
        host == .android
            ? try AndroidDestinations.choose(named, from: listed, environment: environment) : try AppleDestinations.choose(named, from: listed)
    }

    /// The part of the host `status` is of: its families `selection` takes run through its suite here, or on the
    /// machine `device` names through `elsewhere`; nothing to run where it asks for the stale ones and none is.
    private func part(
        of status: ConformanceStatus, selection: ConformanceSelection, record: Bool, device: String?, suites: HostSuite, elsewhere: Elsewhere?
    ) -> Part {
        let (host, stale) = (status.host, status.stale.map(\.name))
        if selection == .changed, stale.isEmpty { return Part(host: host, run: nil) }
        if let elsewhere {
            return Part(host: host) { reporter in
                guard let device else { throw Self.unnamed(host) }
                return try await elsewhere.run(host, selection, record, device, reporter)
            }
        }
        // A host whose driver reads the repository tells its stale families itself; Android's device reads none.
        let families: [String]? = switch selection {
        case .all: nil
        case .families(let names): names
        case .changed: host == .android ? stale : nil
        }
        let revisions = Dictionary(uniqueKeysWithValues: status.families.map { ($0.name, $0.revision) })
        return Part(host: host) { reporter in
            reporter.progress("running \(host.folder)'s conformance families: \(families?.joined(separator: ", ") ?? (selection == .changed ? "the stale ones" : "every one"))")
            return try await suites.run(
                host, filter: Self.filter(for: host, families: families), device: device, recording: record,
                staleOnly: selection == .changed && host != .android, revisions: revisions, api: .leftOut, reporter: reporter).phases
        }
    }

    /// A round's phases: each part's under `host:<host>` - the hosts at once, `atOnce` at a time, none stopping
    /// another - then `documents`, once, where any host had families to run, however its run ended; none where the
    /// one asking keeps the documents itself. A cancelled round throws before the documents.
    static func phases(
        of parts: [Part], atOnce: Int, documents: (@Sendable (BuildReporter) async throws -> SuiteResult.Phase)?, reporter: BuildReporter
    ) async throws -> [SuiteResult.Phase] {
        let suites: [SuitesAtOnce.Suite] = parts.map { part in
            let id = "host:\(part.host.rawValue)"
            return (id, { reporter in
                guard let run = part.run else { return [SuiteResult.Phase(name: "\(id) every family fresh", passed: true)] }
                return try await run(reporter).map { SuiteResult.Phase(name: "\(id) \($0.name)", passed: $0.passed) }
            })
        }
        var phases = try await SuitesAtOnce.run(suites, atOnce: atOnce, reporter: reporter)
        if let documents, parts.contains(where: { $0.run != nil }) { phases.append(try await documents(reporter)) }
        return phases
    }

    /// What a host's suite is filtered by for `families` - every family where none are named: `swift test`'s
    /// expression on a desktop host, each family's test and its parts; the names the test application looks for on
    /// UIKit and Android; the families by name on the Web. What the host declares it realizes -
    /// `exports/<host>.txt`, which the Web writes none of - is held with them, whichever they are.
    static func filter(for host: HostFamily, families: [String]?) -> String {
        let tests = "\(host.folder)ConformanceTests"
        let declared = "\(host.folder)DeclarationExportTests"
        switch host {
        case .web:
            return families?.joined(separator: ",") ?? tests
        case .uikit, .android:
            return ((families?.map { "\(tests).test\($0)" } ?? [tests]) + [declared]).joined(separator: ",")
        default:
            return "\(families.map { "\(tests)/test(\($0.joined(separator: "|")))[0-9]*$" } ?? tests)|\(declared)"
        }
    }
}

extension ConformanceRun.Elsewhere {
    /// `hosts` worked through `work`, the checkout at `checkout` copied to each one's machine.
    public init(hosts: Set<HostFamily>, work: RemoteWork, checkout: URL) {
        self.init(
            hosts: hosts,
            machines: {
                let listed = await work.machines()
                return { host, named in _ = try listed.named(named, for: host) }
            },
            run: { host, selection, record, machine, reporter in
                try await work.conformance(host, selection: selection, record: record, device: machine, checkout: checkout, reporter: reporter)
            })
    }
}
