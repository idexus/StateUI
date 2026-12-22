// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The Android host's suite: its tests a test APK run by its instrumentation on a device or emulator - every test
/// listed, the screen kept on and put back - then what the host declares and every family's verdicts held to their
/// records, and the facade to its API record; or the test APK built alone, with its identity, to run elsewhere.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
struct AndroidSuite {
    /// What the test APK is - no application's `stateui.json`, the suite's own - at StateUI's release.
    static let identity = ApplicationFile(
        identifier: "dev.stateui.androidtests", version: Release.version, build: 1, name: "StateUI Android host tests")

    let plan: HostTestPlan
    let checkout: URL
    let tools: ToolResolver
    let permit: BuildPermit
    /// What the API phase does with its records: holds them, writes them, or is left out of the run.
    var api = APIRecords.held
    let android: AndroidTools
    let destinations: @Sendable () async -> [Destination]

    /// What a test APK built alone says of itself, checked before it runs elsewhere.
    struct Identity: Codable, Equatable {
        var suite: String
        var architecture: Architecture
        /// The checkout's commit it was built from; empty outside git.
        var revision: String
        var swiftSDK: String
    }

    private var tests: URL { plan.package }
    private var product: String { plan.product }

    func run(
        device: String?, filter: TestFilter?, buildOnly: Bool, architecture: Architecture?, artifact: URL?,
        recording revisions: [String: String]? = nil, environment: ProcessEnvironment, reporter: BuildReporter
    ) async throws -> SuiteResult {
        let unlisted = try Self.unlisted(in: tests.appendingPathComponent("Sources"), registry: plan.entry.registry)
        guard unlisted.isEmpty else {
            throw ToolingError(.invalidConfiguration, "Listed nowhere, so never run: \(unlisted.joined(separator: ", ")).")
        }
        if buildOnly {
            guard let architecture else { throw ToolingError(.invalidConfiguration, "Name the architecture the test APK is built for: arm64 or x86_64.") }
            let built = try await build(architecture, environment: environment, reporter: reporter)
            built.lease.release()
            return SuiteResult(suite: "host:android", phases: [SuiteResult.Phase(name: "build", passed: true)], artifactUri: FileURI.string(built.folder))
        }

        var target = try AndroidDestinations.choose(device, from: await destinations(), environment: ProcessInfo.processInfo.environment)
        if !target.booted, target.kind == .emulator { target = try await AndroidDestinations(tools: android).boot(target.id, reporter: reporter) }
        guard let deviceArchitecture = target.architecture else {
            throw ToolingError(.invalidConfiguration, "\(target.name) does not say its ABI.")
        }
        var built: Built?
        // The scratch folder is held until the API records are read from it.
        defer { built?.lease.release() }
        let folder: URL
        if let artifact {
            folder = artifact
            try await check(artifact, for: deviceArchitecture)
        } else {
            built = try await build(deviceArchitecture, environment: environment, reporter: reporter)
            folder = built!.folder
        }
        let apk = folder.appendingPathComponent("\(product).apk")
        let (package, _) = try await AndroidHead.badging(of: apk, tools: android)
        // The device is the run's from the install until what it proved is taken off it.
        let onDevice = try await permit.hold(.device(target.id), for: "the Android host's suite on \(target.name)", reporter: reporter)
        defer { onDevice.release() }
        let passed = try await runTests(apk, package: package, on: target, filter: filter, reporter: reporter)
        var phases = [SuiteResult.Phase(name: "tests", passed: passed)]
        // The device reads no repository: what a run proved is held to the records here, or written there.
        let declared = plan.entry.declarations.map { name in filter?.names(class: name) ?? true } ?? false
        if passed, let revisions {
            phases.append(try await recordMarks(package: package, on: target, revisions: revisions, declared: declared, reporter: reporter))
        } else if passed, filter == nil || filter?.namesConformance(plan.conformance) == true {
            phases += try await holdRecords(package: package, on: target, whole: filter == nil, declared: declared, reporter: reporter)
        }
        onDevice.release()
        if let built, api != .leftOut {
            for module in plan.apiModules {
                let passed = try await recordAPI(built, module: module, environment: environment, reporter: reporter)
                phases.append(SuiteResult.Phase(name: "api \(module)", passed: passed))
            }
        }
        return SuiteResult(suite: "host:android", phases: phases)
    }

    /// The tests no list names, so none would run: a `func test` its class's `allTests` leaves out, a case the runner
    /// does not name.
    static func unlisted(in sources: URL, registry: String?) throws -> [String] {
        guard let registry else { throw ToolingError(.invalidConfiguration, "Missing test registry.") }
        let files = FileManager.default
        let paths = ((files.enumerator(atPath: sources.path)?.allObjects as? [String]) ?? []).filter { $0.hasSuffix(".swift") }.sorted()
        // The registry is the file the manifest names: by its path, else by a name one file alone bears - never one
        // whose name ends the same.
        let named = paths.filter { ($0 as NSString).lastPathComponent == registry }
        guard let found = paths.first(where: { $0 == registry }) ?? (named.count == 1 ? named.first : nil) else {
            throw ToolingError(.invalidConfiguration, named.isEmpty
                ? "No test registry \(registry) in \(sources.path)."
                : "\(named.count) files are named \(registry) in \(sources.path): name the registry by its path.")
        }
        var declarations = AndroidTestRegistry()
        for path in paths {
            let text = try String(contentsOf: sources.appendingPathComponent(path), encoding: .utf8)
            do { try declarations.read(text, runner: path == found, path: path) }
            catch let error as ToolingError {
                throw ToolingError(error.code, "\(path): \(error.message)")
            }
        }
        return try declarations.missing
    }

    static func unlisted(in text: String, runner: String) throws -> [String] {
        var declarations = AndroidTestRegistry()
        try declarations.read(text)
        try declarations.read(runner, runner: true)
        return try declarations.missing
    }

    // MARK: Building

    struct Built {
        /// The scratch folder held, which the caller lets go of once nothing reads what was built.
        var lease: BuildPermit.Lease
        var folder: URL
        var binaries: URL
        var triple: String
        var swiftSDK: String
        var compiler: ProcessExecutable
    }

    /// The test APK built for `architecture` and laid with its identity in a folder of its own.
    private func build(_ architecture: Architecture, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> Built {
        let target = try await BuildTarget.android(device: nil, listed: [], architecture: architecture, tools: android)
        guard let (swiftSDK, ndk) = target.android, let compiler = target.compiler, let abi = AndroidDestinations.abi(of: architecture) else {
            throw ToolingError(.internalError, "The Android target named no Swift SDK.")
        }
        let context = BuildContext(
            application: tests, product: product, host: .android, configuration: .debug, architecture: architecture,
            compiler: (await ToolOutput.text(compiler, ["--version"]))?.split(separator: "\n").first.map(String.init) ?? "",
            sdk: target.sdkIdentity, library: checkout)
        let common = ["--package-path", tests.path, "--scratch-path", context.scratch.path, "--configuration", "debug"] + target.arguments
        let building = target.environment.reduce(environment) { $0.setting($1.key, to: $1.value) }
        let lease = try await permit.hold(.folder(context.scratch), for: "the Android host's suite", reporter: reporter)
        reporter.progress("building the Android host's tests for \(abi)")
        let result = try await ProcessRunner().run(
            ProcessRequest(compiler, arguments: ["build", "--product", product] + common, environment: building), output: reporter.output)
        try Task.checkCancellation()
        guard result.succeeded else { throw ToolingError(.toolFailed, "The Android host's tests did not build.") }
        let binaries = try await ProductFolder.of(compiler, placing: common, environment: building)

        let work = context.scratch.appendingPathComponent("stateui")
        let folder = work.appendingPathComponent("suite")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let head = AndroidHead(
            application: tests, name: product, identity: Self.identity, product: product, library: checkout, configuration: .debug,
            work: work, tools: android)
        _ = try await head.assemble(abi: abi, binaries: binaries, swiftSDK: swiftSDK, ndk: ndk, in: folder, reporter: reporter)
        let identity = Identity(suite: "host:android", architecture: architecture, revision: await revision(), swiftSDK: swiftSDK)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(identity).write(to: folder.appendingPathComponent("suite.json"))
        return Built(
            lease: lease, folder: folder, binaries: binaries, triple: target.arguments.last ?? "", swiftSDK: swiftSDK, compiler: compiler)
    }

    /// The checkout's commit, or empty outside git.
    private func revision() async -> String {
        (await ToolOutput.standardOutput(.name("git"), ["-C", checkout.path, "rev-parse", "HEAD"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Refuses a test APK built for another suite, architecture or commit than this run's.
    private func check(_ artifact: URL, for architecture: Architecture) async throws {
        guard let data = try? Data(contentsOf: artifact.appendingPathComponent("suite.json")),
              let identity = try? JSONDecoder().decode(Identity.self, from: data)
        else { throw ToolingError(.invalidConfiguration, "\(artifact.path) holds no suite.json: build it with --build-only.") }
        guard identity.suite == "host:android" else {
            throw ToolingError(.invalidConfiguration, "\(artifact.path) is \(identity.suite)'s, not host:android's.")
        }
        guard identity.architecture == architecture else {
            throw ToolingError(.invalidConfiguration, "The test APK is built for \(identity.architecture.rawValue), the device runs \(architecture.rawValue).")
        }
        let here = await revision()
        guard identity.revision.isEmpty || here.isEmpty || identity.revision == here else {
            throw ToolingError(.invalidConfiguration, "The test APK was built from \(identity.revision), this checkout stands at \(here).")
        }
    }

    // MARK: Running

    /// The settings a run puts on the device `serial` before its tests: an emulator shows no system error dialog -
    /// an "isn't responding" one would take the tests' window's focus, and the clipboard with it - as CI's emulator
    /// does; a phone's settings stay its owner's.
    static func settings(beforeTestsOn serial: String) -> [[String]] {
        serial.hasPrefix("emulator-") ? [["settings", "put", "global", "hide_error_dialogs", "1"]] : []
    }

    /// The tests run on `device` by their instrumentation, each line saying where the run stands followed from the
    /// device's log; the screen kept on for the run and put back; whether the run's last word says no failure.
    private func runTests(_ apk: URL, package: String, on device: Destination, filter: TestFilter?, reporter: BuildReporter) async throws -> Bool {
        let adb = ProcessExecutable.path(android.adb.path)
        let shell = { (arguments: [String]) in ["-s", device.id, "shell"] + arguments }
        reporter.progress("installing on \(device.name)")
        try await ToolStep.run(adb, ["-s", device.id, "install", "-r", apk.path], limit: .seconds(600))
        // The verdicts of a run before this one stay in the APK's files: none may stand for this run's.
        try await ToolStep.run(adb, shell(["run-as", package, "rm", "-rf", "files/marks"]))
        try await layRecords(for: package, on: device)

        let stayOn = (await ToolOutput.standardOutput(adb, shell(["settings", "get", "global", "stay_on_while_plugged_in"])) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let awake = ["0": "false", "1": "ac", "2": "usb", "4": "wireless"][stayOn] ?? "true"
        // A phone may refuse the power service to the shell: its own "Stay awake" then holds.
        await ToolStep.regardless(adb, shell(["svc", "power", "stayon", "usb"]))
        await ToolStep.regardless(adb, shell(["input", "keyevent", "KEYCODE_WAKEUP"]))
        await ToolStep.regardless(adb, shell(["wm", "dismiss-keyguard"]))
        for setting in Self.settings(beforeTestsOn: device.id) { await ToolStep.regardless(adb, shell(setting)) }

        await ToolStep.regardless(adb, ["-s", device.id, "logcat", "-c"])
        let follower = Task {
            try await ProcessRunner().run(ProcessRequest(adb, arguments: ["-s", device.id, "logcat", "-v", "raw", "-s", "StateUI"]), output: { line in
                if line.text.firstMatch(of: /\[\d+\/\d+\]/) != nil { reporter.output(line) }
            })
        }
        let said = Gathered()
        reporter.progress("running the Android host's tests on \(device.name)")
        // adb joins its arguments into shell text. A validated selector cannot contain a single quote.
        let selection = filter.map { ["-e", "filter", "'\($0.written)'"] } ?? []
        let instrument = shell(["am", "instrument", "-w"] + selection + ["\(package)/stateui.android.test.StateUITestRunner"])
        var failure: (any Error)?
        do {
            _ = try await ProcessRunner().run(ProcessRequest(adb, arguments: instrument), output: { line in
                said.add(line)
                reporter.output(line)
            })
        } catch {
            failure = error
        }
        follower.cancel()
        _ = try? await follower.value
        await ToolStep.regardless(adb, shell(["svc", "power", "stayon", awake]))
        if let failure { throw failure }
        try Task.checkCancellation()

        let summary = said.lines(of: .standardOutput).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .last { $0.firstMatch(of: /^Executed \d+ tests?, with \d+ failures?/) != nil }
        guard let summary else {
            reporter.output(ProcessOutput(stream: .standardError, text: "The tests reported nothing - read: adb -s \(device.id) logcat -s StateUI"))
            return false
        }
        if let filter, summary.hasPrefix("Executed 0 tests") {
            reporter.output(ProcessOutput(stream: .standardError, text: "No test matched \(filter.written): a run of none proves nothing."))
            return false
        }
        let lines = said.lines(of: .standardOutput) + said.lines(of: .standardError)
        guard TestRun.matched(filter, by: ReportedTest.reported(in: lines, runner: .android), conformance: plan.conformance, reporter) else {
            return false
        }
        if !summary.contains(" with 0 failures") {
            // What the system did to the tests' window, said, so a failure nobody watched names its cause.
            let log = await ToolOutput.standardOutput(adb, ["-s", device.id, "logcat", "-d", "-v", "time"]) ?? ""
            for line in log.split(separator: "\n").suffix(4000)
                where line.contains("Denying clipboard access to \(package)") || line.contains("ANR in") || line.contains("isn't responding") {
                reporter.output(ProcessOutput(stream: .standardError, text: String(line)))
            }
            return false
        }
        return true
    }

    /// The marks recorded of the host and the revisions they stand at, laid in the test APK's files: the device reads
    /// no repository, and a test there holds them to what the host's register says.
    private func layRecords(for package: String, on device: Destination) async throws {
        let adb = ProcessExecutable.path(android.adb.path)
        let staged = "/data/local/tmp/stateui-recorded"
        let shell = { (arguments: [String]) in ["-s", device.id, "shell"] + arguments }
        try await ToolStep.run(adb, shell(["rm", "-rf", staged]))
        try await ToolStep.run(adb, shell(["mkdir", "-p", staged]))
        for path in ["lib/StateUI/exports/marks/android", "lib/StateUI/StateUI.Conformance/revisions.txt"] {
            try await ToolStep.run(adb, ["-s", device.id, "push", checkout.appendingPathComponent(path).path, staged + "/"])
        }
        try await ToolStep.run(adb, shell(["run-as", package, "rm", "-rf", "files/recorded"]))
        try await ToolStep.run(adb, shell(["run-as", package, "mkdir", "-p", "files"]))
        try await ToolStep.run(adb, shell(["run-as", package, "cp", "-r", staged, "files/recorded"]))
        await ToolStep.regardless(adb, shell(["rm", "-rf", staged]))
    }

    /// What the host declares, and every family's verdicts, taken off the device and held to their records.
    private func holdRecords(
        package: String, on device: Destination, whole: Bool, declared: Bool, reporter: BuildReporter
    ) async throws -> [SuiteResult.Phase] {
        let adb = ProcessExecutable.path(android.adb.path)
        let read = { (file: String) async in
            await ToolOutput.standardOutput(adb, ["-s", device.id, "exec-out", "run-as", package, "cat", file]) ?? ""
        }
        let exports = checkout.appendingPathComponent("lib/StateUI/exports")
        let kept = (try? String(contentsOf: exports.appendingPathComponent("android.txt"), encoding: .utf8)) ?? ""
        let declarationsHeld = declared ? Self.lines(await read("files/android.txt")) == Self.lines(kept) : true
        if !declarationsHeld {
            reporter.output(ProcessOutput(stream: .standardError, text:
                "lib/StateUI/exports/android.txt is not what the host declares - a registration changed, or something stopped being realized."))
        }

        let names = (await ToolOutput.standardOutput(adb, ["-s", device.id, "exec-out", "run-as", package, "ls", "files/marks/android"]) ?? "")
            .split(whereSeparator: \.isWhitespace).map(String.init).filter { $0.hasSuffix(".txt") }.sorted()
        let marks = exports.appendingPathComponent("marks/android")
        let recorded = ((try? FileManager.default.contentsOfDirectory(atPath: marks.path)) ?? []).filter { $0.hasSuffix(".txt") }.sorted()
        var differ: [String] = []
        if whole, names != recorded { differ.append("the families run (\(names.count)) are not those recorded (\(recorded.count))") }
        if names.isEmpty { differ.append("no family's verdicts were proved") }
        for name in names {
            let run = Self.verdicts(await read("files/marks/android/\(name)"))
            let held = Self.verdicts((try? String(contentsOf: marks.appendingPathComponent(name), encoding: .utf8)) ?? "")
            if Self.lines(run) != Self.lines(held) { differ.append(name) }
        }
        if !differ.isEmpty {
            reporter.output(ProcessOutput(stream: .standardError, text:
                "lib/StateUI/exports/marks/android is not what this run proved: \(differ.prefix(12).joined(separator: ", "))."))
        }
        return (declared ? [SuiteResult.Phase(name: "declarations android.txt", passed: declarationsHeld)] : [])
            + [SuiteResult.Phase(name: "marks android", passed: differ.isEmpty)]
    }

    /// Every family's verdicts the run proved, taken off the device and written into the repository's marks, each
    /// under the revision `revisions` gives its family - the device reads no repository.
    private func recordMarks(
        package: String, on device: Destination, revisions: [String: String], declared: Bool, reporter: BuildReporter
    ) async throws -> SuiteResult.Phase {
        let adb = ProcessExecutable.path(android.adb.path)
        let marks = checkout.appendingPathComponent("lib/StateUI/exports/marks/android")
        if declared {
            let declaration = await ToolOutput.standardOutput(
                adb, ["-s", device.id, "exec-out", "run-as", package, "cat", "files/android.txt"], limit: .seconds(60)) ?? ""
            if !declaration.isEmpty {
                try Data((declaration.hasSuffix("\n") ? declaration : declaration + "\n").utf8)
                    .write(to: marks.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("android.txt"))
            }
        }
        let names = (await ToolOutput.standardOutput(adb, ["-s", device.id, "exec-out", "run-as", package, "ls", "files/marks/android"]) ?? "")
            .split(whereSeparator: \.isWhitespace).map(String.init).filter { $0.hasSuffix(".txt") }.sorted()
        for name in names {
            let proved = await ToolOutput.standardOutput(
                adb, ["-s", device.id, "exec-out", "run-as", package, "cat", "files/marks/android/\(name)"], limit: .seconds(60)) ?? ""
            let revision = revisions[Self.family(of: name)] ?? "1.1"
            // Read line by line, the text lost the line end every verdict file closes with.
            try Data("# revision \(revision)\n\(proved)\(proved.hasSuffix("\n") ? "" : "\n")".utf8).write(to: marks.appendingPathComponent(name))
        }
        reporter.progress("recorded \(names.count) verdict files of Android's")
        return SuiteResult.Phase(name: "marks android recorded", passed: !names.isEmpty)
    }

    /// The family a verdict file is of: `Button.txt`, a part's `VisualElement-3.txt`.
    static func family(of file: String) -> String {
        let name = String(file.dropLast(file.hasSuffix(".txt") ? 4 : 0))
        guard let dash = name.lastIndex(of: "-"), Int(name[name.index(after: dash)...]) != nil else { return name }
        return String(name[..<dash])
    }

    /// A verdict file's verdicts, the line naming its revision aside: two runs at other revisions compare by them.
    static func verdicts(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("# revision ") }.joined(separator: "\n")
    }

    /// `text`'s lines, line ends and a last empty line aside: a device's answer ends lines as it does.
    private static func lines(_ text: String) -> [String] {
        var lines = text.replacingOccurrences(of: "\r", with: "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        while lines.last == "" { lines.removeLast() }
        return lines
    }

    /// The facade the build made, held to its API record for the ABI's triple and the Swift SDK.
    private func recordAPI(_ built: Built, module: String, environment: ProcessEnvironment, reporter: BuildReporter) async throws -> Bool {
        reporter.progress("checking the API record")
        let shown = await ToolOutput.text(built.compiler, ["sdk", "configure", "--show-configuration", built.swiftSDK, built.triple]) ?? ""
        let value = { (key: String) in
            shown.split(separator: "\n").first { $0.hasPrefix("\(key): ") }.map { String($0.dropFirst(key.count + 2)) } ?? ""
        }
        let android = checkout.appendingPathComponent("lib/StateUI/StateUI.Android/Sources/CStateUIAndroid/include/module.modulemap").path
        let host = checkout.appendingPathComponent("lib/StateUI/StateUI.Host/CStateUIHost/module.modulemap").path
        let arguments = ["-resource-dir", value("swiftResourcesPath"), "-Xcc", "-fmodule-map-file=\(android)", "-Xcc", "-fmodule-map-file=\(host)"]
        let held = environment.forAPIRecord(api).setting("STATEUI_API_MODULE", to: module)
            .setting("STATEUI_API_MODULES", to: built.binaries.path).setting("STATEUI_API_TRIPLE", to: built.triple)
            .setting("STATEUI_API_SDK", to: value("sdkRootPath")).setting("STATEUI_API_ARGUMENTS", to: arguments.joined(separator: "\n"))
        return try await TestRun.swift(
            tools.swift, TestManifest(checkout).check("api.module"),
            held, reporter, scratch: .leased(permit))
    }
}
