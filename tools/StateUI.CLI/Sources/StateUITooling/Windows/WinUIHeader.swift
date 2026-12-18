// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

extension WinUIProjection {
    /// Gives SwiftPM the precompiled projection for this relay, shared by applications and the host's suite.
    /// Design: docs/design/tooling/winui-heads.md#the-projection
    func environment(
        for architecture: Architecture, configuration: BuildConfiguration, tools: ToolResolver,
        in environment: ProcessEnvironment, reporter: BuildReporter
    ) async throws -> ProcessEnvironment {
        try await ready(reporter: reporter)
        guard let compiler = tools.toolchainProgram("clang") else {
            throw ToolingError(.missingToolchain, "The Swift toolchain's clang is missing.")
        }
        let clang = ProcessExecutable.path(compiler.path)
        let header = folder.deletingLastPathComponent().appendingPathComponent("Sources/CStateUIWinUI/Projection.h")
        let triple = architecture == .arm64 ? "aarch64-unknown-windows-msvc" : "x86_64-unknown-windows-msvc"
        let flags = [
            "-target", triple, "-std=c++20", "-fno-cxx-modules", "-fpascal-strings", "-fvisibility-inlines-hidden",
            "-fblocks", "-D_MT", "-D_DLL", "-Xclang", "--dependent-lib=msvcrt", "-DSWIFT_PACKAGE", "-DXcode",
            "-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", "-I", folder.path,
        ] + (configuration == .debug ? ["-O0", "-DDEBUG=1", "-gdwarf"] : ["-Os"])
        let arguments = flags + ["-x", "c++-header", header.path]
        // The driver's plan includes its version and the resolved SDK and C++ search paths.
        let output = Gathered()
        let request = ProcessRequest(
            clang, arguments: ["-###"] + arguments + ["-o", "Projection.pch"], environment: environment,
            workingDirectory: folder.path, timeout: .seconds(30))
        guard try await ProcessRunner().run(request, output: output.add).succeeded else {
            throw ToolingError(.toolFailed, "Clang did not describe how it builds the WinUI projection.")
        }
        let plan = (arguments + output.lines(of: .standardError)).joined(separator: "\n")
        var identity = Data((WinUIPackages.stamp + "\n" + plan + "\n").utf8)
        identity.append(try Data(contentsOf: header))
        let file = folder.appendingPathComponent("\(SHA256.hex(identity).prefix(24)).pch")
        let lease = try await permit.hold(.folder(file), for: "the precompiled WinUI projection", reporter: reporter)
        defer { lease.release() }
        let files = FileManager.default
        let prepared = environment.setting("STATEUI_WINUI_PCH", to: file.path)
        if files.fileExists(atPath: file.path) {
            let empty = folder.appendingPathComponent("\(UUID().uuidString).cpp")
            try Data().write(to: empty)
            defer { try? files.removeItem(at: empty) }
            let check = flags + ["-include-pch", file.path, "-fsyntax-only", empty.path]
            if await ToolOutput.standardOutput(clang, check, environment: environment) != nil {
                return prepared
            }
        }
        reporter.progress("precompiling the C++/WinRT projection for \(architecture.rawValue) \(configuration.rawValue)")
        let temporary = folder.appendingPathComponent("\(UUID().uuidString).pch")
        defer { if files.fileExists(atPath: temporary.path) { try? files.removeItem(at: temporary) } }
        try await ToolStep.run(clang, arguments + ["-o", temporary.path], environment: environment, limit: .seconds(300))
        if files.fileExists(atPath: file.path) { try files.removeItem(at: file) }
        try files.moveItem(at: temporary, to: file)
        return prepared
    }
}
