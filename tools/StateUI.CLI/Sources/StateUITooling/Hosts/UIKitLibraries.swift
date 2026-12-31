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

    static func verify(_ program: URL, in frameworks: URL, platform: URL?) throws {
        let files = FileManager.default
        var pending = [program]
        var seen = Set<String>()
        var paths = Set<String>()
        while let image = pending.popLast() {
            let libraries = try MachOLibraries(image)
            if image == program { paths = libraries.paths }
            for name in libraries.dependencies {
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
