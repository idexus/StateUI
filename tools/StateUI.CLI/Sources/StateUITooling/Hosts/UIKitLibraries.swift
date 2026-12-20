// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import Foundation
import StateUIToolingProtocol

/// The runpath shared by UIKit applications and the simulator suite, checked against the staged Mach-O images.
/// Design: docs/design/tooling/apple-bundles.md#a-uikit-bundle
enum UIKitLibraries {
    private static let runpath = "@executable_path/Frameworks"
    static let linkerArguments = ["-Xlinker", "-rpath", "-Xlinker", runpath]

    static func verify(_ program: URL, in frameworks: URL, platform: URL?) async throws {
        let files = FileManager.default
        var pending = [program]
        var seen = Set<String>()
        var paths = Set<String>()
        while let image = pending.popLast() {
            let commands = try await ToolStep.run(.name("otool"), ["-l", image.path])
            var dependencies: [String] = []
            var command = ""
            for line in commands.split(separator: "\n") {
                let field = line.trimmingCharacters(in: .whitespaces)
                if field.hasPrefix("cmd ") { command = String(field.dropFirst(4)) }
                guard let end = field.range(of: " (offset ", options: .backwards)?.lowerBound else { continue }
                if image == program, command == "LC_RPATH", field.hasPrefix("path ") {
                    paths.insert(String(field[..<end].dropFirst(5)))
                }
                guard ["LC_LOAD_DYLIB", "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB"].contains(command),
                      field.hasPrefix("name @rpath/") else { continue }
                dependencies.append(String(field[..<end].dropFirst("name @rpath/".count)))
            }
            guard !command.isEmpty else {
                throw ToolingError(.toolFailed, "No Mach-O load commands in \(image.path).")
            }
            for name in dependencies where name.hasSuffix(".dylib") {
                guard seen.insert(name).inserted else { continue }
                if let platform, paths.contains(platform.path), files.isReadableFile(atPath: platform.appendingPathComponent(name).path) {
                    continue
                }
                let library = frameworks.appendingPathComponent(name)
                guard files.isReadableFile(atPath: library.path) else {
                    throw ToolingError(.toolFailed, "\(image.lastPathComponent) needs \(name), missing from \(frameworks.path).")
                }
                pending.append(library)
            }
        }
        if !seen.isEmpty, !paths.contains(runpath) {
            throw ToolingError(.toolFailed, "\(program.lastPathComponent) has no runpath \(runpath).")
        }
    }
}
#endif
