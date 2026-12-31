// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The work every client of the tool asks for, by the tooling API's methods: the terminal's commands and an
/// editor's JSON-RPC requests both call it.
public struct ToolingService: Sendable {
    /// The packages this connection indexes, and as which host.
    private let indexLeases: IndexLeases

    /// A service for this process, its index leases kept in `leases`.
    public init(leases: IndexLeases = IndexLeases()) {
        indexLeases = leases
    }

    /// The tool's name and release.
    public static let identity = ToolIdentity(name: "stateui", version: Release.version)

    /// The tool's name, release, API versions and machine, and the hosts it builds - beside its own, those of the
    /// machines paired with the project holding `folder` - `server/info`.
    public func serverInfo(in folder: URL? = nil) -> ServerInfo {
        let remotes = folder.map { (try? RemoteMachines(project: $0).list()) ?? [] } ?? []
        return ServerInfo(
            server: Self.identity, apiVersions: Release.apiVersions, machine: .current, hosts: HostPlaces.available(remotes: remotes),
            workFolder: HostPlaces.workFolder)
    }

    /// The project holding `folder` - `project/describe`.
    public func describeProject(containing folder: URL) async throws -> Project {
        try await ProjectReader().describe(containing: folder)
    }

    /// Why `name` cannot name a `kind` made in `parent` - its rule, or a folder already there - or a verdict taking
    /// it - `name/check`.
    public func checkName(_ name: String, of kind: NameKind, in parent: URL?) -> NameVerdict {
        let rule = switch kind {
        case .application: ApplicationMaker.problem(with: name)
        case .workspace: WorkspaceMaker.problem(with: name)
        }
        return NameVerdict(problem: rule ?? parent.flatMap { Folders.taken(RealPath.of($0).appendingPathComponent(name)) })
    }

    /// Creates a reusable library and its tests without adding an application to the workspace.
    public func createComponent(_ name: String, in parent: URL, from checkout: URL?) throws -> String {
        let library = try Self.library(for: parent, requested: checkout, workspace: Workspace.nearest(from: parent))
        return try ComponentMaker.make(name, in: parent, from: library).path
    }

    private static func library(for parent: URL, requested checkout: URL?, workspace: Workspace?) throws -> URL {
        // A workspace has one library: an application listed in it builds with that, never with a checkout of its own.
        if let checkout, let workspace, let library = workspace.library, RealPath.of(checkout).path != RealPath.of(library).path {
            throw ToolingError(
                .invalidConfiguration,
                "\(workspace.folder.path) builds with \(library.path): a package made in it does too. Change the"
                    + " workspace's library (`stateui project library`), or make the package outside the workspace.")
        }
        guard let checkout = checkout ?? workspace?.library ?? Checkout.holding(parent)?.root else {
            throw ToolingError(
                .projectNotFound, "No StateUI checkout is named for \(parent.path): name one with --checkout, or in a"
                    + " stateui-workspace.json's library.")
        }
        return checkout
    }

    /// Makes application `name` in `parent` from a checkout's HelloWorld - `checkout`, else the workspace's library,
    /// else the checkout `parent` stands in - named `identifier`, and lists it in the workspace, else gives it the
    /// `.gitignore` a workspace has - `project/create`. A standalone application can turn off the authoring guide.
    public func createApplication(
        _ name: String, identifier: String? = nil, platforms: [HostFamily]? = nil, in parent: URL, from checkout: URL?,
        authoring: Bool = true
    ) async throws -> ProjectCreation {
        var workspace = try Workspace.nearest(from: parent)
        if let workspace, !authoring {
            throw ToolingError(.invalidConfiguration,
                "This workspace shares one AGENTS.md. Run stateui project authoring --disable in \(workspace.folder.path).")
        }
        let checkout = try Self.library(for: parent, requested: checkout, workspace: workspace)
        let made = try ApplicationMaker().make(name, identifier: identifier, platforms: platforms, in: parent, from: checkout)
        var created = [FileURI.string(made)]
        if workspace == nil {
            // An application standing alone keeps what its builds and the tool write out of git, and holds the StateUI
            // section of its `AGENTS.md`, as a workspace does for those it lists.
            try Data(WorkspaceMaker.ignored(cloned: false).utf8).write(to: made.appendingPathComponent(".gitignore"))
            try (authoring ? AuthorInstructions.enable(checkout) : .disable).write(in: made)
        }
        if workspace != nil {
            try workspace?.add(made)
            created.append(FileURI.string(workspace!.folder.appendingPathComponent(WorkspaceFile.name)))
        }
        let project = try await ProjectReader().describe(containing: made)
        return ProjectCreation(project: project, createdUris: created)
    }

    /// The releases of `repository` from `minimum`, newest first - `releases/list`.
    public func listReleases(of repository: String?, from minimum: String?) async throws -> ReleaseList {
        let repository = repository ?? Release.repository
        let releases = try await ReleaseCatalog().releases(of: repository, from: minimum ?? Release.oldestUsable)
        return ReleaseList(repository: repository, releases: releases)
    }

    /// Makes workspace `name` in `parent`, building with `checkout` or `release`, with a first `application` -
    /// `workspace/create`. The workspace's authoring choice applies to every application in it.
    public func createWorkspace(
        _ name: String, in parent: URL, checkout: URL?, release: String?, repository: String?, application: String?,
        authoring: Bool = true
    ) async throws -> WorkspaceChange {
        try await WorkspaceMaker().make(
            name, in: parent, library: try Self.library(checkout, release, repository), application: application, authoring: authoring)
    }

    /// Makes `checkout` or `release` the library of the project `folder` stands in - `project/useLibrary`: the
    /// application standing alone, whose manifest names a checkout from then on, else the workspace, every listed
    /// application's manifest and its file naming a checkout or a release cloned into it. An application a workspace
    /// lists builds with the workspace's.
    /// Design: docs/design/tooling/projects.md#a-library-changed
    public func useLibrary(in folder: URL, checkout: URL?, release: String?, repository: String?) async throws -> LibraryChange {
        let folder = RealPath.of(RealPath.lexical(folder))
        let chosen = try Self.library(checkout, release, repository)
        if let application = ProjectReader.application(holding: folder) {
            guard case .checkout(let named) = chosen else {
                throw ToolingError(
                    .invalidConfiguration,
                    "A release is cloned into a workspace's StateUI/: name a checkout for \(application.lastPathComponent),"
                        + " or change its workspace's library.")
            }
            if let workspace = try Workspace.nearest(from: application),
               try workspace.applications().contains(where: { RealPath.of($0).path == RealPath.of(application).path }) {
                throw ToolingError(
                    .invalidConfiguration,
                    "\(application.lastPathComponent) builds with its workspace's library: change it in"
                        + " \(workspace.folder.path).")
            }
            guard Checkout.library(at: named) != nil else {
                throw ToolingError(.projectNotFound, "No StateUI checkout stands at \(named.path).")
            }
            var rewritten = try ApplicationManifest.naming(named, in: application)
            if let guide = try AuthorInstructions.refresh(named).change(in: application) {
                rewritten.append(guide)
            }
            for (manifest, text) in rewritten { try Data(text.utf8).write(to: manifest) }
            return LibraryChange(
                projectUri: FileURI.string(application), library: ApplicationMaker.relativePath(from: application, to: named),
                changedUris: rewritten.map { FileURI.string($0.manifest) })
        }
        guard var workspace = try Workspace.nearest(from: folder) else {
            throw ToolingError(
                .projectNotFound, "No StateUI application or stateui-workspace.json stands in or above \(folder.path).")
        }
        let library: URL
        var cloned: ClonedRelease?
        switch chosen {
        case .checkout(let named):
            guard Checkout.library(at: named) != nil else {
                throw ToolingError(.projectNotFound, "No StateUI checkout stands at \(named.path).")
            }
            library = named
        case .release(let release, let repository):
            let clone = try await Self.replaceClone(in: workspace.folder, with: release, of: repository)
            cloned = clone
            library = clone.clone
        }
        let rewritten: [URL]
        do {
            rewritten = try workspace.use(library)
        } catch {
            cloned?.undo()
            throw error
        }
        cloned?.keep()
        return LibraryChange(
            projectUri: FileURI.string(workspace.folder), library: workspace.file.library?.path ?? "",
            changedUris: rewritten.map(FileURI.string))
    }

    private static func library(_ checkout: URL?, _ release: String?, _ repository: String?) throws -> WorkspaceMaker.Library {
        switch (checkout, release) {
        case (let checkout?, nil): return .checkout(checkout)
        case (nil, let release?): return .release(release, repository: repository ?? Release.repository)
        default: throw ToolingError(.invalidConfiguration, "Name one library: a checkout or a release.")
        }
    }

    /// A release cloned into a workspace's `StateUI/`, the clone it replaced kept aside until the change stands:
    /// `keep()` lets that go, `undo()` puts it back, so a change refused after the clone leaves the workspace as it was.
    /// Design: docs/design/tooling/projects.md#a-library-changed
    private struct ClonedRelease {
        let clone: URL
        let aside: URL?

        func keep() {
            if let aside { try? FileManager.default.removeItem(at: aside) }
        }

        func undo() {
            let files = FileManager.default
            try? files.removeItem(at: clone)
            if let aside { try? files.moveItem(at: aside, to: clone) }
        }
    }

    /// Clones `release` into `workspace`'s `StateUI/`, in place of a clone there with no changes of its own, which
    /// stands aside until the change is kept or undone.
    private static func replaceClone(in workspace: URL, with release: String, of repository: String) async throws -> ClonedRelease {
        let files = FileManager.default
        let clone = workspace.appendingPathComponent("StateUI")
        let staging = workspace.appendingPathComponent(".StateUI.stateui-new-\(UUID().uuidString.lowercased())")
        let aside = workspace.appendingPathComponent(".StateUI.stateui-old-\(UUID().uuidString.lowercased())")
        if files.fileExists(atPath: clone.path) {
            let changes = Gathered()
            let status = ProcessRequest(ToolResolver().git, arguments: ["-C", clone.path, "status", "--porcelain"])
            let result = try? await ProcessRunner().run(status, output: changes.add)
            guard result?.succeeded == true, changes.lines(of: .standardOutput).isEmpty else {
                throw ToolingError(.alreadyExists, "\(clone.path) holds changes of its own; it is left as it is.")
            }
        }
        do {
            _ = try await ReleaseCatalog().clone(release, of: repository, into: staging)
        } catch {
            try? files.removeItem(at: staging)
            throw error
        }
        let replacing = files.fileExists(atPath: clone.path)
        if replacing { try files.moveItem(at: clone, to: aside) }
        do {
            try files.moveItem(at: staging, to: clone)
        } catch {
            try? files.removeItem(at: staging)
            if replacing { try? files.moveItem(at: aside, to: clone) }
            throw error
        }
        return ClonedRelease(clone: clone, aside: replacing ? aside : nil)
    }

    /// What this machine has of every component it needs - `toolchain/check` - and, where `query` names a guest, then
    /// what that guest has of what a head of its host needs, for the application and checkout of its project.
    public func checkToolchain(_ query: ToolchainQuery = ToolchainQuery()) async -> ToolchainReport {
        let here = await Doctor().check()
        guard let device = query.device, let host = query.host else { return here }
        let projectFolder = query.projectUri.flatMap { try? FileURI.url($0) }
        let remotes = projectFolder.map { (try? RemoteMachines(project: $0).list()) ?? [] } ?? []
        if let paired = remotes.first(where: { $0.name == device && $0.machineHosts.contains(host) }) {
            // A guest paired is checked as a guest: the way to it, then inside it.
            let guests = HostPlaces.place(of: host) == .guest ? await ParallelsGuests().list() : []
            if !guests.contains(where: { $0.name == device || $0.id == device }) {
                return ToolchainReport(findings: here.findings + (await RemoteDoctor().check(host: host, machine: paired)).findings)
            }
        }
        var folders: [URL] = []
        if let folder = projectFolder, let project = try? await ProjectReader().describe(containing: folder) {
            // The project itself travels through the connection; the checkout is shared, as the guest's tool is laid from it.
            folders.append(contentsOf: project.applications.compactMap { $0.libraryUri.flatMap { try? FileURI.url($0) } })
        }
        var seen: Set<String> = []
        let there = await GuestDoctor(guests: ParallelsGuests())
            .check(host: host, device: device, folders: folders.filter { seen.insert($0.standardizedFileURL.path).inserted })
        return ToolchainReport(findings: here.findings + there.findings)
    }

    /// Lays the stateui of the checkout `folder` builds with in `device`, a guest of this Mac; its program's path
    /// there.
    public func prepareGuest(_ device: String, in folder: URL, reporter: BuildReporter) async throws -> String {
        let guests = ParallelsGuests()
        guard let prlctl = guests.prlctl else {
            throw ToolingError(.missingToolchain, "Parallels Desktop's prlctl is not here: its Pro or Business edition has it.")
        }
        guard let guest = await guests.list().first(where: { $0.name == device || $0.id == device }) else {
            throw ToolingError(.invalidConfiguration, "No guest named \(device) stands here: `stateui devices` lists them.")
        }
        let project = try? await ProjectReader().describe(containing: folder)
        guard let library = project?.applications.compactMap(\.libraryUri).first.flatMap({ try? FileURI.url($0) })
            ?? Checkout.holding(folder)?.root
        else { throw ToolingError(.projectNotFound, "No StateUI checkout stands in or above \(folder.path).") }
        return try await GuestPreparation(commands: GuestCommands(prlctl: prlctl, guest: guest)).lay(checkout: library, reporter: reporter)
    }

    /// Pairs this Mac with the guest `device` names as with any machine of the network: its stateui's service laid to
    /// start with its user's session, listening on `port`, the guest kept by its name with the project holding `folder`.
    public func pairGuest(_ device: String, port: UInt16, in folder: URL, reporter: BuildReporter) async throws -> RemoteMachine {
        let project = try? await ProjectReader().describe(containing: folder)
        guard let library = project?.applications.compactMap(\.libraryUri).first.flatMap({ try? FileURI.url($0) })
            ?? Checkout.holding(folder)?.root
        else { throw ToolingError(.projectNotFound, "No StateUI checkout stands in or above \(folder.path).") }
        return try await GuestPairing(guests: ParallelsGuests()).pair(
            device, port: port, checkout: library, remotes: RemoteMachines(project: folder), reporter: reporter)
    }

    /// The suites the folder holding `folder` - a checkout, a workspace, an application - holds for `host`, in the
    /// order they are best run - `tests/discover`.
    public func discoverTests(for host: HostFamily?, in folder: URL, suite id: String? = nil) async throws -> TestSuiteList {
        var list = try await discoverSuites(for: host, in: folder)
        if let id {
            guard let suite = list.suites.first(where: { $0.id == id }) else {
                throw ToolingError(.invalidConfiguration, "Unknown suite \(id).")
            }
            list.tests = try await Self.package(suite, manifest: TestManifest.nearest(folder)).list(BuildReporter())
        }
        return list
    }

    private func discoverSuites(for host: HostFamily?, in folder: URL) async throws -> TestSuiteList {
        if let manifest = try TestManifest.nearest(folder) {
            let elsewhere = RemoteWork.elsewhere(host, remotes: try RemoteMachines(project: folder).list())
            return try manifest.discover(host, elsewhere: elsewhere)
        }
        if FileManager.default.fileExists(atPath: folder.appendingPathComponent("Package.swift").path),
           !FileManager.default.fileExists(atPath: folder.appendingPathComponent("stateui.json").path),
           !FileManager.default.fileExists(atPath: folder.appendingPathComponent(WorkspaceFile.name).path) {
            return TestSuiteList(host: host, suites: TestDiscovery.suites(in: folder, host: host, applications: []))
        }
        let project = try await describeProject(containing: folder)
        let root = try project.workspaceUri.map(FileURI.url) ?? FileURI.url(project.rootUri)
        let applications = try project.applications.map { try FileURI.url($0.packageUri) }
        let elsewhere = RemoteWork.elsewhere(host, remotes: try RemoteMachines(project: folder).list())
        return TestSuiteList(
            host: host, suites: TestDiscovery.suites(in: root, host: host, applications: applications, elsewhere: elsewhere))
    }

    /// Runs suite `request.suite` of the folder holding `folder` - `tests/run`.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for a suite the folder does not hold for the host.
    public func runTests(_ request: TestRunRequest, in folder: URL, reporter: BuildReporter) async throws -> SuiteResult {
        let listed = try await discoverTests(for: request.host, in: folder)
        guard let suite = listed.suites.first(where: { $0.id == request.suite }) else {
            throw ToolingError(.invalidConfiguration, "No suite \(request.suite) here for \(request.host?.rawValue ?? "plain Swift"): \(listed.suites.map(\.id).joined(separator: ", ")).")
        }
        if suite.kind == .host, let names = request.selectors, request.filter == nil, request.ids == nil {
            var hostRequest = request
            hostRequest.selectors = nil
            hostRequest.filter = try TestFilter(names.joined(separator: ",")).written
            return try await runTests(hostRequest, in: folder, reporter: reporter)
        }
        if request.ids != nil || request.selectors != nil {
            guard request.filter == nil, request.device == nil else {
                throw ToolingError(.invalidConfiguration, "Conflicting selection or unsupported remote selection.")
            }
            return try await Self.package(suite, manifest: TestManifest.nearest(folder))
                .run(names: request.selectors, ids: request.ids, reporter: reporter)
        }
        // A package run here takes no device - its project's runner neither: refused before anything opens it.
        if suite.kind != .host, let device = request.device {
            throw ToolingError(.invalidConfiguration, "\(suite.id) runs here and takes no device, so --device \(device) would go unused.")
        }
        if let manifest = try TestManifest.nearest(folder),
           manifest.suites.contains(where: { $0.id == suite.id && $0.runner == .project }) {
            guard request.filter == nil else { throw ToolingError(.invalidConfiguration, "Use selectors or IDs for a project runner.") }
            return try await Self.package(suite, manifest: manifest).run(names: nil, ids: nil, reporter: reporter)
        }
        if suite.onDevice, request.device == nil {
            throw ToolingError(.invalidConfiguration, "\(suite.id) runs on a device: name it.")
        }
        // A host's suite goes the repository's one road: where it runs, and whether its device is taken.
        if suite.kind == .host, let host = suite.host {
            let ran = try await testSuite("host:\(host.rawValue)", filter: request.filter, device: request.device, in: folder, reporter: reporter)
            return SuiteResult(suite: suite.id, phases: ran.phases)
        }
        return try await TestRunner(tools: ToolResolver()).run(suite, filter: request.filter, reporter: reporter)
    }

    /// What an editor's language server indexes `host`'s code with - `index/describe`: its scratch folder, and the
    /// triple and SDK a host whose heads run elsewhere compiles for.
    public func describeIndex(of host: HostFamily?) async -> IndexContext {
        await IndexContexts(tools: ToolResolver()).describe(host)
    }

    /// Holds the packages `rootUris` names as `host` for this connection - `index/acquire` - or names the package
    /// another connection indexes as another host.
    public func acquireIndex(_ host: HostFamily?, rootUris: [String]) async throws -> IndexLease {
        try await indexLeases.acquire(host, roots: try rootUris.map(FileURI.url))
    }

    /// Takes every index's scratch folder away from the folders `rootUris` name - `index/clean` - but for those
    /// another connection indexes, by whatever path they are named, answered as conflicts and left as they stand.
    public func cleanIndex(in rootUris: [String]) async throws -> IndexCleaning {
        let cleaned = try await indexLeases.cleaning(try rootUris.map(FileURI.url), IndexContexts.clean)
        return IndexCleaning(
            removedUris: cleaned.removed.map(FileURI.string), conflicts: cleaned.conflicts.isEmpty ? nil : cleaned.conflicts)
    }

    /// Where `host`'s heads can run from this machine - `devices/list`, as its place says (`HostPlaces`): this machine
    /// itself, UIKit's iPhones, iPads and simulators, Android's devices and emulators, the Web's browsers, and on a Mac
    /// the virtual machines of GTK's and WinUI's systems; and after them the machines paired with the project holding
    /// `folder` whose own programs `host`'s heads run as, a guest paired listed once, as a guest; then the devices of
    /// the machines paired that run `host` on theirs, each named by its `machine`.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for a host whose heads this machine does not build, nor a
    ///   machine paired, or a project's paired machines the tool does not read.
    public func listDestinations(of host: HostFamily, in folder: URL? = nil) async throws -> DestinationList {
        let remotes = try folder.map { try RemoteMachines(project: $0).list() } ?? []
        var destinations: [Destination]
        switch HostPlaces.place(of: host) {
        case .machine:
            destinations = [HostPlaces.machine()]
        case .device where host == .uikit:
            #if os(macOS)
            destinations = await AppleDestinations().list()
            #else
            destinations = []
            #endif
        case .device:
            destinations = await AndroidDestinations().list()
        case .browser:
            destinations = await Browsers.list()
        case .guest:
            // A guest paired is reached through its service, and a debugger with it.
            let system = ParallelsGuests.system(for: host)
            destinations = await ParallelsGuests().list().filter { $0.system == system }.map { guest in
                var destination = ParallelsGuests.destination(of: guest)
                destination.debugger = remotes.contains { $0.name == guest.name }
                return destination
            }
        case .remote, nil:
            destinations = []
        }
        let listed = Set(destinations.map(\.name))
        let paired = remotes.filter { $0.machineHosts.contains(host) && !listed.contains($0.name) }
        let theirs = remotes.filter { $0.deviceHosts.contains(host) }
        guard HostPlaces.place(of: host) != nil || !paired.isEmpty || !theirs.isEmpty else {
            let built = HostPlaces.available(remotes: remotes).map(\.host.rawValue).joined(separator: ", ")
            throw ToolingError(.invalidConfiguration, "This machine builds no heads of \(host.rawValue), nor a machine paired: \(built.isEmpty ? "none" : built).")
        }
        return DestinationList(
            host: host, destinations: destinations + paired.map(HostPlaces.remote) + (await RemoteWork.devices(of: host, on: theirs)))
    }

    /// The work of `request` on another machine, where it asks for one - a guest of this Mac, a machine paired with the
    /// project holding `folder`; nil where it is worked here.
    private static func elsewhere(_ request: BuildRequest, in folder: URL) throws -> RemoteWork? {
        let remotes = try RemoteMachines(project: try request.projectUri.map(FileURI.url) ?? folder).list()
        return try RemoteWork.asks(request, remotes: remotes) ? RemoteWork(guests: ParallelsGuests(), remotes: remotes) : nil
    }

    /// Builds `request`'s application and publishes it - `application/build`.
    public func build(_ request: BuildRequest, in folder: URL, operation: String, reporter: BuildReporter) async throws -> BuildResult {
        let chosen = try ApplicationBuilder.chosen(request, in: folder)
        if let elsewhere = try Self.elsewhere(chosen, in: folder) { return try await elsewhere.build(chosen, in: folder, reporter: reporter) }
        return try await ApplicationBuilder().build(request, in: folder, operation: operation, reporter: reporter)
    }

    /// Builds `request`'s application and readies it for a debugger to start on this machine - `application/prepare`: a
    /// GTK head installed and a copy of it running stopped; its build, and how LLDB starts its program.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for a head that runs elsewhere than on this machine itself,
    ///   which `application/run` readies on its device, browser or guest.
    public func prepare(_ request: BuildRequest, in folder: URL, operation: String, reporter: BuildReporter) async throws -> PreparedApplication {
        let chosen = try ApplicationBuilder.chosen(request, in: folder)
        guard let host = chosen.host, HostPlaces.place(of: host) == .machine else {
            throw ToolingError(.invalidConfiguration, "A head of \(chosen.host?.rawValue ?? "no host") does not run on this machine itself: application/run readies it for a debugger where it runs.")
        }
        let built = try await ApplicationBuilder().build(chosen, in: folder, operation: operation, reporter: reporter)
        try await DesktopLaunch.ready(built)
        let project = try await ProjectReader().describe(containing: folder)
        let working = try project.workspaceUri.map(FileURI.url) ?? FileURI.url(project.rootUri)
        return PreparedApplication(build: built, debugger: DebugDescriptors.program(try FileURI.url(built.programUri), working: working))
    }

    /// Builds `request`'s application for release and lays it out to be shipped - `application/package`.
    public func package(_ request: BuildRequest, in folder: URL, operation: String, reporter: BuildReporter) async throws -> BuildResult {
        let chosen = try ApplicationBuilder.chosen(request, in: folder)
        if let elsewhere = try Self.elsewhere(chosen, in: folder) { return try await elsewhere.package(chosen, in: folder, reporter: reporter) }
        return try await ApplicationBuilder().package(request, in: folder, operation: operation, reporter: reporter)
    }

    /// gdb's commands for a GTK head run under it on `architecture`.
    public static func gdbCommands(for architecture: Architecture) -> String {
        GTKHead.gdbCommands(for: architecture)
    }

    /// Installs the artifact at `artifact` where its host shows it - `application/install`.
    public func install(_ artifact: URL) async throws -> InstallResult {
        try await ApplicationInstaller().install(artifact)
    }

    /// Builds `request`'s application, starts it and follows it until it ends - `application/run`.
    public func run(_ request: RunRequest, in folder: URL, operation: String, reporter: RunReporter) async throws -> RunResult {
        var chosen = request
        chosen.build = try ApplicationBuilder.chosen(request.build, in: folder)
        if let elsewhere = try Self.elsewhere(chosen.build, in: folder) { return try await elsewhere.run(chosen, in: folder, reporter: reporter) }
        return try await ApplicationRunner().run(request, in: folder, operation: operation, reporter: reporter)
    }

    /// Runs suite `suite` - `host:<host>` - of the StateUI checkout holding `folder`, `filter`ed where given, a UIKit
    /// or Android one on the device `device` names, a GTK or WinUI one on a Mac in the guest it names; an Android one
    /// built alone for `architecture`, or run from `artifact`, what such a build made.
    ///
    /// - Throws: ``ToolingError`` `PROJECT_NOT_FOUND` outside a checkout, `INVALID_CONFIGURATION` for a suite there is
    ///   none of.
    public func testSuite(
        _ suite: String, filter: String?, device: String? = nil, buildOnly: Bool = false, architecture: Architecture? = nil,
        artifact: URL? = nil, testID: String? = nil, configuration: BuildConfiguration? = nil,
        threadSanitizer: Bool = false, in folder: URL, reporter: BuildReporter
    ) async throws -> SuiteResult {
        if !suite.hasPrefix("host:") {
            guard !buildOnly, architecture == nil, artifact == nil else {
                throw ToolingError(.invalidConfiguration, "These build options require a host suite.")
            }
            return try await packageSuite(suite, filter: filter, testID: testID, device: device,
                                          configuration: configuration, threadSanitizer: threadSanitizer, in: folder, reporter: reporter)
        }
        guard configuration == nil, !threadSanitizer else {
            throw ToolingError(.invalidConfiguration, "A host suite controls its own build settings.")
        }
        guard testID == nil else { throw ToolingError(.invalidConfiguration, "Use --filter with a host suite.") }
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        // A filter no host reads is refused here, before anything is copied to another machine.
        _ = try filter.map(TestFilter.init)
        guard suite.hasPrefix("host:"), let host = HostFamily(rawValue: String(suite.dropFirst("host:".count))) else {
            throw ToolingError(.invalidConfiguration, "No suite \(suite): host:appkit, host:uikit, host:android, host:winui, host:gtk and host:web are.")
        }
        let remotes = try RemoteMachines(project: folder).list()
        if RemoteWork.elsewhere(host, remotes: remotes) || RemoteWork.asks(host, device: device, remotes: remotes) {
            guard device != nil else {
                throw ToolingError(.invalidConfiguration, "\(suite) runs on another machine: name a guest or a machine paired with --device (`stateui devices --host \(host.rawValue)`).")
            }
            return try await RemoteWork(guests: ParallelsGuests(), remotes: remotes).test(host, filter: filter, device: device, checkout: checkout, reporter: reporter)
        }
        // A device a suite run here takes none of would go unsaid: refused, naming the road to another machine.
        if let device, host != .uikit, host != .android {
            throw ToolingError(.invalidConfiguration, "\(suite) runs on this Mac and takes no device, so --device \(device) would go unused. To run it on another machine, take it through the plan: `stateui repo test --plan native --suite \(suite) --device \(device)`.")
        }
        return try await HostSuite(checkout: checkout).run(
            host, filter: filter, device: device, buildOnly: buildOnly, architecture: architecture, artifact: artifact, reporter: reporter)
    }

    /// Where the conformance verdicts of `hosts` - every host where none is named - stand in the StateUI checkout
    /// holding `folder`, as the library's own reader of a revision says.
    ///
    /// - Throws: ``ToolingError`` `PROJECT_NOT_FOUND` outside a checkout, `TOOL_FAILED` where the reader does not answer.
    public func conformanceStatus(of hosts: [HostFamily], in folder: URL, reporter: BuildReporter) async throws -> [ConformanceStatus] {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        return try await ConformanceMetadata(checkout: checkout, tools: ToolResolver())
            .statuses(of: hosts.isEmpty ? HostFamily.allCases : hosts, reporter: reporter)
    }

    /// Holds the API records of the StateUI checkout holding `folder` - the library's, or with `host` its facade's,
    /// backends' and testing module's, after the host's suite builds and runs them - or writes them where `record`.
    public func apiRecords(
        host: HostFamily?, record: Bool, device: String?, in folder: URL, reporter: BuildReporter
    ) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        let suites = HostSuite(checkout: checkout)
        guard let host else { return try await suites.runLibraryAPI(recording: record, reporter: reporter) }
        return try await suites.run(host, device: device, api: record ? .recorded : .held, reporter: reporter)
    }

    /// Runs the `kind` plan of the StateUI checkout holding `folder` - its suite `only` where named - on the device
    /// `device` names for UIKit and Android, or on the machine it names: a guest of this Mac, a machine paired -
    /// `repository/plan`.
    public func runPlan(
        _ kind: PlanKind, only: String?, device: String?, in folder: URL, reporter: BuildReporter
    ) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        let elsewhere = RemoteWork(guests: ParallelsGuests(), remotes: try RemoteMachines(project: folder).list())
        if let device, await elsewhere.names(device) {
            return try await elsewhere.plan(kind, only: only, device: device, checkout: checkout, reporter: reporter)
        }
        return try await RepositoryPlan(checkout: checkout).run(kind, only: only, device: device, reporter: reporter)
    }

    /// Holds each application's release Web module of the StateUI checkout holding `folder` - `application`'s alone
    /// where named - within its size budget.
    public func checkWebSizes(application: String?, in folder: URL, reporter: BuildReporter) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        return SuiteResult(suite: "web-size", phases: try await WebSizes(checkout: checkout).run(application: application, reporter: reporter))
    }

    /// Holds the handbook's own outputs of the StateUI checkout holding `folder` - the dictionary and the platform
    /// contract (`documents`), else the samples' listings and review - to what stands, or writes them where `update`.
    public func handbook(samples: Bool, update: Bool, in folder: URL, reporter: BuildReporter) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        let handbook = Handbook(checkout: checkout, tools: ToolResolver())
        let phase = samples ? try await handbook.samples(update: update, reporter: reporter)
            : try await handbook.documents(update: update, reporter: reporter)
        return SuiteResult(suite: samples ? "samples" : "docs", phases: [phase])
    }

    /// Runs the conformance families `selection` takes of each of `hosts`, at once, in the StateUI checkout holding
    /// `folder` - UIKit's and Android's on the device of `devices` that is theirs, a host this machine works on
    /// another on the machine of `devices` that works it - recording their verdicts where `record`, then holding the
    /// documents to the marks, or rendering them, once: unless the one asking keeps them itself (`documents`).
    ///
    /// - Throws: ``ToolingError`` `PROJECT_NOT_FOUND` outside a checkout; `INVALID_CONFIGURATION`, before any host
    ///   starts, for an unknown family, a device that is not one host's, and a host worked elsewhere whose machine is
    ///   not named.
    public func runConformance(
        _ hosts: [HostFamily], selection: ConformanceSelection, record: Bool, devices: [String], documents: Bool = true, in folder: URL,
        reporter: BuildReporter
    ) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        let remotes = try RemoteMachines(project: folder).list()
        let away = Set(hosts.filter { host in
            RemoteWork.elsewhere(host, remotes: remotes) || devices.contains { RemoteWork.asks(host, device: $0, remotes: remotes) }
        })
        let elsewhere = away.isEmpty
            ? nil : ConformanceRun.Elsewhere(hosts: away, work: RemoteWork(guests: ParallelsGuests(), remotes: remotes), checkout: checkout)
        return try await ConformanceRun(checkout: checkout).run(
            hosts, selection: selection, record: record, devices: devices, elsewhere: elsewhere, documents: documents, reporter: reporter)
    }

    /// Packages `editor`'s extension from the checkout holding `folder` - `repository/integrationPackage`.
    ///
    /// - Throws: ``ToolingError`` `PROJECT_NOT_FOUND` outside a checkout, `TOOL_FAILED` where npm failed.
    public func packageIntegration(_ editor: Editor, in folder: URL, reporter: BuildReporter) async throws -> EditorExtension {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        return try await EditorIntegration(checkout: checkout).package(editor, reporter: reporter)
    }

    /// Installs a packaged extension with the editor's command line - `repository/integrationInstall`.
    ///
    /// - Throws: ``ToolingError`` `TOOL_FAILED` where the editor refused it, or does not list it at its version.
    public func installIntegration(_ request: IntegrationInstallRequest, reporter: BuildReporter) async throws -> EditorExtension {
        try await EditorIntegration.install(request.editorExtension, with: try FileURI.url(request.editorExecutableUri), reporter: reporter)
    }

    /// Packages the tool's own distribution from the checkout holding `folder` into `output` - its
    /// `artifacts/stateui` where none is named - and reads the archive back, each a phase.
    ///
    /// - Throws: ``ToolingError`` `PROJECT_NOT_FOUND` outside a checkout.
    public func packageDistribution(into output: URL?, in folder: URL, reporter: BuildReporter) async throws -> SuiteResult {
        guard let checkout = Checkout.holding(folder)?.root else {
            throw ToolingError(.projectNotFound, "No StateUI checkout holds \(folder.path).")
        }
        let target = output ?? checkout.appendingPathComponent("artifacts/stateui")
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        return try await ToolDistribution(checkout: checkout, tools: ToolResolver()).package(into: target, reporter: reporter)
    }

    /// `work` given a reporter whose words reach `context` in the order they were said.
    private static func reporting<Result: Sendable>(
        _ context: OperationContext, _ work: (RunReporter) async throws -> Result
    ) async throws -> Result {
        try await reporting(tell: { each in
            switch each {
            case .progress(let words): await context.progress(OperationProgress(stage: words))
            case .output(let line): await context.output(Array((line.text + "\n").utf8), on: line.stream == .standardError ? .stderr : .stdout)
            case .started(let application): await context.started(application)
            }
        }, work)
    }

    /// `work` given a reporter whose words `tell` takes in the order they were said - every one told before the work's
    /// end is, a failure's last words included, as an operation ended takes no more.
    static func reporting<Result: Sendable>(
        tell: @escaping @Sendable (Reported) async -> Void, _ work: (RunReporter) async throws -> Result
    ) async throws -> Result {
        let (said, saying) = AsyncStream<Reported>.makeStream()
        let telling = Task {
            for await each in said { await tell(each) }
        }
        let reporter = RunReporter(
            build: BuildReporter(progress: { saying.yield(.progress($0)) }, output: { saying.yield(.output($0)) }),
            started: { saying.yield(.started($0)) }, output: { saying.yield(.output($0)) })
        let result: Result
        do {
            result = try await work(reporter)
        } catch {
            saying.finish()
            await telling.value
            throw error
        }
        saying.finish()
        await telling.value
        return result
    }

    /// The workspace a connection opened, as a folder.
    private static func folder(of caller: RequestContext) throws -> URL {
        guard let uri = caller.workspaceUri else {
            throw ToolingError(.projectNotFound, "No project is named, and the connection opened no workspace.")
        }
        return try FileURI.url(uri)
    }

    /// The methods an editor calls, each answered by this service.
    public var methods: Methods {
        var methods = Methods()
        methods.query("server/info") { (_: NoParameters, caller: RequestContext) in serverInfo(in: try? Self.folder(of: caller)) }
        methods.query("toolchain/check") { (query: ToolchainQuery) in await checkToolchain(query) }
        methods.query("devices/list") { (query: DestinationQuery, caller: RequestContext) in
            try await listDestinations(of: query.host, in: try? Self.folder(of: caller))
        }
        methods.query("index/describe") { (query: IndexQuery) in await describeIndex(of: query.host) }
        methods.query("tests/discover") { (query: TestDiscoveryQuery, caller: RequestContext) in
            try await discoverTests(for: query.host, in: try query.folderUri.map(FileURI.url) ?? Self.folder(of: caller), suite: query.suite)
        }
        methods.mutation("tests/run") { (request: TestRunRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await runTests(request, in: try request.folderUri.map(FileURI.url) ?? Self.folder(of: caller), reporter: reporter.build)
            }
        }
        methods.query("index/clean") { (query: IndexQuery) in try await cleanIndex(in: query.rootUris ?? []) }
        methods.query("index/acquire") { (query: IndexQuery) in try await acquireIndex(query.host, rootUris: query.rootUris ?? []) }
        methods.mutation("repository/conformance") { (request: ConformanceRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await runConformance(
                    [request.host], selection: request.selection, record: request.record, devices: request.device.map { [$0] } ?? [],
                    documents: request.documents ?? true, in: try request.folderUri.map(FileURI.url) ?? Self.folder(of: caller),
                    reporter: reporter.build)
            }
        }
        methods.mutation("repository/plan") { (request: PlanRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await runPlan(
                    request.kind, only: request.only, device: request.device,
                    in: try request.folderUri.map(FileURI.url) ?? Self.folder(of: caller), reporter: reporter.build)
            }
        }
        methods.mutation("repository/integrationPackage") { (request: IntegrationPackageRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await packageIntegration(request.editor, in: try Self.folder(of: caller), reporter: reporter.build)
            }
        }
        methods.mutation("repository/integrationInstall") { (request: IntegrationInstallRequest, context: OperationContext) in
            try await Self.reporting(context) { reporter in try await installIntegration(request, reporter: reporter.build) }
        }
        methods.mutation("application/build") { (request: BuildRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await build(request, in: try Self.folder(of: caller), operation: context.operationId, reporter: reporter.build)
            }
        }
        methods.mutation("application/prepare") { (request: BuildRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await prepare(request, in: try Self.folder(of: caller), operation: context.operationId, reporter: reporter.build)
            }
        }
        methods.mutation("application/package") { (request: BuildRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await package(request, in: try Self.folder(of: caller), operation: context.operationId, reporter: reporter.build)
            }
        }
        methods.mutation("application/install") { (request: InstallRequest, _: OperationContext) in
            try await install(try FileURI.url(request.artifactUri))
        }
        methods.mutation("application/run") { (request: RunRequest, context: OperationContext, caller: RequestContext) in
            try await Self.reporting(context) { reporter in
                try await run(request, in: try Self.folder(of: caller), operation: context.operationId, reporter: reporter)
            }
        }
        methods.query("name/check") { (check: NameCheck) in
            checkName(check.name, of: check.kind, in: try check.parentUri.map(FileURI.url))
        }
        methods.query("releases/list") { (query: ReleaseQuery) in
            try await listReleases(of: query.repository, from: query.minimum)
        }
        methods.mutation("workspace/create") { (request: WorkspaceRequest, _: OperationContext) in
            try await createWorkspace(
                request.name, in: try FileURI.url(request.parentUri), checkout: try request.checkoutUri.map(FileURI.url),
                release: request.release, repository: request.repository, application: request.application)
        }
        methods.mutation("project/useLibrary") { (request: LibraryRequest, _: OperationContext, caller: RequestContext) in
            guard let uri = request.projectUri ?? caller.workspaceUri else {
                throw ToolingError(.projectNotFound, "No project is named, and the connection opened no workspace.")
            }
            return try await useLibrary(
                in: try FileURI.url(uri), checkout: try request.checkoutUri.map(FileURI.url), release: request.release,
                repository: request.repository)
        }
        methods.query("folder/survey") { (request: FolderSurveyRequest) in try FolderFiles.survey(request) }
        methods.query("files/write") { (request: FilesWriteRequest) in try FolderFiles.write(request) }
        methods.query("file/read") { (request: FileReadRequest) in try FolderFiles.read(request) }
        methods.query("files/remove") { (request: FilesRemoveRequest) in try FolderFiles.remove(request) }
        methods.mutation("project/create") { (request: ApplicationRequest, _: OperationContext) in
            try await createApplication(
                request.name, identifier: request.identifier, platforms: request.platforms, in: try FileURI.url(request.parentUri),
                from: try request.checkoutUri.map(FileURI.url))
        }
        methods.query("settings/get") { (request: SettingsRequest, context: RequestContext) in
            guard let uri = request.projectUri ?? context.workspaceUri else {
                throw ToolingError(.projectNotFound, "No project is named, and the connection opened no workspace.")
            }
            return try settings(in: try FileURI.url(uri), application: request.application)
        }
        methods.mutation("settings/set") { (change: SettingsChange, _: OperationContext, caller: RequestContext) in
            guard let uri = change.projectUri ?? caller.workspaceUri else {
                throw ToolingError(.projectNotFound, "No project is named, and the connection opened no workspace.")
            }
            return try changeSettings(change, in: try FileURI.url(uri))
        }
        methods.query("project/describe") { (reference: ProjectReference, context: RequestContext) in
            guard let uri = reference.projectUri ?? context.workspaceUri else {
                throw ToolingError(.projectNotFound, "No project is named, and the connection opened no workspace.")
            }
            return try await describeProject(containing: try FileURI.url(uri))
        }
        return methods
    }
}

/// What a build said, kept in order on its way to an editor.
/// A word an operation's work says: how far it came, a program's line, an application started.
enum Reported: Sendable {
    case progress(String)
    case output(ProcessOutput)
    case started(LaunchedApplication)
}
