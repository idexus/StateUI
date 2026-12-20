// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

extension ToolingService {
    /// Compiles evidence and records or checks the local reference for a StateUI checkout.
    public func reference(in folder: URL, record: Bool, reporter: BuildReporter) async throws -> String {
        guard let checkout = Checkout.holding(folder) else {
            throw ToolingError(.projectNotFound, "Run this command inside the StateUI checkout.")
        }
        do {
            return try await ReferenceRecorder(checkout: checkout, reporter: reporter).run(record: record)
        } catch let error as ToolingError { throw error }
        catch is CancellationError { throw CancellationError() }
        catch { throw ToolingError(.toolFailed, "Could not build the reference: \(error)") }
    }
}

/// The producer runs only on a developer checkout. Reading an installed index never builds the library.
struct ReferenceRecorder: Sendable {
    let checkout: Checkout
    let reporter: BuildReporter
    private let tools = ToolResolver()
    private var files: FileManager { .default }
    private var root: URL { checkout.root }

    struct Inputs: Decodable {
        let module: String
        let examples: [[String: String]]
        let sdk: String
    }

    /// The compiler and its extractor must read the same module format.
    /// Design: docs/design/tooling/explain.md#records
    private func compiler() async throws -> URL {
        guard let swiftc = tools.toolchainProgram("swiftc") else {
            throw ToolingError(.toolFailed, "Cannot find swiftc in the selected Swift toolchain.")
        }
        #if os(macOS)
        if swiftc.path == "/usr/bin/swiftc" {
            guard let found = await ToolOutput.standardOutput(.path("/usr/bin/xcrun"), ["--find", "swiftc"]),
                  found.hasPrefix("/") else {
                throw ToolingError(.toolFailed, "xcrun cannot locate swiftc in the selected Xcode toolchain.")
            }
            return URL(fileURLWithPath: found)
        }
        #endif
        return swiftc
    }

    private func program(_ executable: URL, _ arguments: [String]) async throws -> String {
        let output = Gathered()
        let name = executable.lastPathComponent
        guard files.isExecutableFile(atPath: executable.path) else {
            throw ToolingError(.toolFailed, "Cannot run \(name) in the selected Swift toolchain at \(executable.path).")
        }
        let result = try await ProcessRunner().run(
            ProcessRequest(.path(executable.path), arguments: arguments, workingDirectory: root.path, timeout: .seconds(180)), output: output.add)
        guard result.succeeded else {
            throw ToolingError(.toolFailed, "\(name): \(output.lines(of: .standardError).prefix(8).joined(separator: "\n"))")
        }
        return output.lines(of: .standardOutput).joined(separator: "\n")
    }

    private func verify(_ role: String, input: URL) async throws {
        let check = try TestManifest(root).check(role)
        let env = ProcessEnvironment.inherited.removing("STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS", "STATEUI_UPDATE_SAMPLES")
            .setting("STATEUI_EXPLAIN_EXAMPLES", to: input.path)
        reporter.progress("checking \(role)")
        guard try await TestRun.swift(tools.swift, check, env, reporter, scratch: .leased(BuildPermit())) else {
            throw ToolingError(.toolFailed, "The \(role) check failed. The reference was not updated.")
        }
    }

    func run(record: Bool) async throws -> String {
        let directory = root.appendingPathComponent(ReferenceIndex.location)
        let scratch = files.temporaryDirectory.appendingPathComponent("stateui-reference-\(UUID().uuidString)")
        try files.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: scratch) }
        let input = scratch.appendingPathComponent("examples.json")
        let digest = try ReferenceIndex.fingerprint(root)
        async let api: Void = verify("api.check", input: input)
        async let recipes: Void = verify("explain.recipes", input: input)
        async let examples: Void = verify("explain.examples", input: input)
        _ = try await (api, recipes, examples)
        try await verify("docs.check", input: input)
        let data = try JSONDecoder().decode(Inputs.self, from: Data(contentsOf: input))
        let swiftc = try await compiler()
        let suffix = swiftc.pathExtension.isEmpty ? "" : "." + swiftc.pathExtension
        let extractor = swiftc.deletingLastPathComponent().appendingPathComponent("swift-symbolgraph-extract" + suffix)
        let targetInfo = try await program(swiftc, ["-print-target-info"])
        let info = try JSONSerialization.jsonObject(with: Data(targetInfo.utf8)) as? [String: Any]
        guard var target = (info?["target"] as? [String: Any])?["triple"] as? String else {
            throw ToolingError(.toolFailed, "swiftc did not report its target.")
        }
        #if os(macOS)
        let system = ProcessInfo.processInfo.operatingSystemVersion
        if let os = target.range(of: "macosx") {
            target = String(target[..<os.upperBound]) + "\(system.majorVersion).\(system.minorVersion)"
        }
        #endif
        for module in ["StateUI", "StateUITesting"] {
            var args = ["-module-name", module, "-I", data.module, "-target", target, "-minimum-access-level", "public",
                        "-skip-synthesized-members", "-output-dir", scratch.path]
            if !data.sdk.isEmpty { args += ["-sdk", data.sdk] }
            args += ["-Xcc", "-fmodule-map-file=" + root.appendingPathComponent("lib/StateUI/StateUI.Host/CStateUIHost/module.modulemap").path]
            _ = try await program(extractor, args)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let builder = ReferenceBuilder(root: root)
        let symbols = try builder.symbols(graphs: scratch)
        let evidence = try builder.evidence(examples: data.examples)
        var lines = Data()
        for symbol in symbols { lines.append(try encoder.encode(symbol)); lines.append(10) }
        let records = [ReferenceIndex.symbols: lines, "evidence.json": try encoder.encode(evidence)]
        let checks = records.mapValues { SHA256.hex($0) }
        guard try ReferenceIndex.fingerprint(root) == digest else {
            throw ReferenceIndex.issue("STALE_INDEX", "Reference inputs changed during generation. Run the command again.")
        }
        if !record {
            let current = try ReferenceIndex.load(root)
            guard current.manifest.files == checks else {
                throw ReferenceIndex.issue("STALE_INDEX", "The compiler or handbook evidence differs. Run stateui repo explain record.")
            }
        } else {
            let library = await checkout.library(runner: ProcessRunner(), tools: tools)
            let manifest = ReferenceIndex.Manifest(
                schema: ReferenceIndex.schema, version: library.release ?? "unknown", revision: library.revision,
                fingerprint: digest, files: checks, swift: info?["compilerVersion"] as? String ?? "unknown",
                target: target, tool: Release.version, features: [], conditions: ["DEBUG", "SWIFT_PACKAGE"])
            if let current = try? ReferenceIndex.load(root), current.manifest.files == checks,
               current.manifest.swift == manifest.swift, current.manifest.target == target,
               current.manifest.version == manifest.version, current.manifest.tool == manifest.tool {
                return "Reference unchanged (\(symbols.count) declarations)."
            }
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            for name in records.keys.sorted() {
                try records[name]!.write(to: directory.appendingPathComponent(name), options: .atomic)
            }
            encoder.outputFormatting.insert(.prettyPrinted)
            try encoder.encode(manifest).write(to: directory.appendingPathComponent("manifest.json"), options: .atomic)
        }
        return "\(record ? "Recorded" : "Checked") \(symbols.count) declarations in \(directory.path)."
    }
}
