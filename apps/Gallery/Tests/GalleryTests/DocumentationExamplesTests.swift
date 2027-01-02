// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// The handbook's Swift examples compile.
///
/// Every fenced `swift` block in README.md and docs is compiled against the
/// library this package just built. A listing that names a removed member,
/// misspells a modifier, or hands over the wrong value fails with its document
/// and line.
///
/// A block is compiled as the BODY OF A FUNCTION, which is what lets a listing
/// read as it would inside a page - `@State var counter = 0` beside a
/// `Text("\(counter)")` - without every example carrying a `struct` around it:
/// local types, local property wrappers, statements and `try await` are all
/// allowed there. `private` is dropped first, because a local variable cannot
/// wear it and a listing is not asked to know that. A block declaring what
/// only a file can hold - an `extension`, a `protocol`, a `public` type,
/// a class - is compiled at file scope instead.
///
/// The blocks are compiled in parallel, one `swiftc -emit-sil` each,
/// against the `.swiftmodule` this package's own build wrote - so the check
/// costs seconds, and needs nothing installed beyond the toolchain running it.
@MainActor
final class DocumentationExamplesTests: XCTestCase {
    /// A fenced block, with its document and opening line.
    struct Example {
        let document: String
        let line: Int
        let source: String
        var fileScope: Bool {
            source.split(separator: "\n").contains { line in
                let head = line.trimmingCharacters(in: .whitespaces)
                // A listing's model - a class of `@State` properties - is
                // declared at file scope, where an application declares one.
                return ["extension ", "protocol ", "@_cdecl", "@main", "@MainActor ", "public ", "open ",
                        "final class ", "class ", "private final class ", "private class "]
                    .contains { head.hasPrefix($0) }
            }
        }
    }

    /// What the lanes write their failures into.
    ///
    /// A CLASS rather than a captured `var`, because a lane is a concurrently
    /// executing closure and Swift refuses to let one MUTATE a variable it
    /// captured - which is an error and not a warning, so the suite would not
    /// compile at all on Windows while the same source built on a Mac. The
    /// lock is the type's own, so one place knows how this is shared.
    private final class Failures: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(String, Int, String)] = []

        /// Writes down one listing that would not compile.
        func add(_ document: String, _ line: Int, _ output: String) {
            lock.lock()
            defer { lock.unlock() }
            items.append((document, line, output))
        }

        /// Every failure, by document and line.
        var sorted: [(String, Int, String)] {
            lock.lock()
            defer { lock.unlock() }
            return items.sorted {
                $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 < $1.0
            }
        }
    }

    func testEveryDocumentationExampleCompiles() throws {
        let documents = try Self.documents()
        for topic in ["concepts", "interface", "internals", "hosts", "controls"] {
            XCTAssertTrue(documents.contains { $0.0.hasPrefix("docs/\(topic)/") }, "docs/\(topic) was not read")
        }
        let examples = try documents.flatMap { document, url in
            Self.swiftBlocks(
                in: try String(contentsOf: url, encoding: .utf8),
                document: document)
        }
        XCTAssertGreaterThan(examples.count, 4, "the handbook has lost its examples")

        guard let module = Self.builtModuleDirectory() else {
            // Never a skip: a check that did not run reads as one that passed.
            return XCTFail("no StateUI.swiftmodule beside the test bundle - no example was compiled")
        }
        let sdk = try Self.sdkPath()
        let scratch = FileManager.default.temporaryDirectory
            .appendingPathComponent("stateui-documentation-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        // One file per block, then every file compiled at once - each in
        // its own process so a failure names one listing and not the lot.
        let failures = Failures()
        let group = DispatchGroup()
        let lanes = DispatchSemaphore(value: max(2, ProcessInfo.processInfo.activeProcessorCount - 1))

        let recording = ProcessInfo.processInfo.environment["STATEUI_EXPLAIN_EXAMPLES"]
        var published: [[String: String]] = []
        for (index, example) in examples.enumerated() {
            let file = scratch.appendingPathComponent("example_\(index)_\(example.line).swift")
            // WRITTEN STRAIGHT, never atomically: an atomic write goes to a
            // temporary beside the file and renames it, and on Windows that
            // rename loses a race often enough to see - `Win32Error(code: 32)`,
            // a sharing violation, on one listing in a run of a hundred and
            // thirty. The path is fresh and nobody is reading it, so there is
            // nothing for atomicity to protect.
            var wrapped = Self.wrap(example)
            if recording != nil {
                guard !example.document.hasPrefix("docs/hosts/"), !example.document.hasPrefix("docs/internals/"),
                      !example.source.contains("@_spi"), !example.source.contains("GalleryUI") else { continue }
                wrapped = wrapped.replacingOccurrences(of: "@testable import GalleryUI\n", with: "")
                published.append(["calls": file.appendingPathExtension("calls").path,
                                  "document": example.document, "line": String(example.line),
                                  "source": example.source, "compiled": wrapped])
            }
            try Data(wrapped.utf8).write(to: file)
            group.enter()
            lanes.wait()
            DispatchQueue.global().async {
                defer { lanes.signal(); group.leave() }
                let output = Self.compile(file, module: module, sdk: sdk,
                                          applicationSettings: true, capture: recording != nil)
                if let output {
                    failures.add(example.document, example.line, output)
                }
            }
        }
        group.wait()

        if let recording, failures.sorted.isEmpty {
            for index in published.indices {
                published[index]["calls"] = try String(contentsOfFile: published[index]["calls"]!, encoding: .utf8)
            }
            let input: [String: Any] = ["module": module.path, "examples": published, "sdk": sdk ?? ""]
            try JSONSerialization.data(withJSONObject: input, options: [.sortedKeys])
                .write(to: URL(fileURLWithPath: recording))
        }
        for (document, line, output) in failures.sorted {
            XCTFail("\(document):\(line) does not compile:\n\(output)")
        }
    }

    // MARK: - Reading the document

    /// Every ```swift block, with the line number of its opening fence. A fence
    /// saying more than the language is left alone: ```swift quote is QUOTED
    /// from somewhere else - a line of the library's own source or a manifest,
    /// not an example anybody would write - and ```swift listing <name> is CUT
    /// from the Gallery's code that its host's build compiles, which
    /// `SampleListingsTests` holds it to.
    static func swiftBlocks(in text: String, document: String) -> [Example] {
        var examples: [Example] = []
        var open: Int? = nil
        var body: [String] = []
        // A fence may be indented - a listing inside a numbered list is -
        // so both fences are read trimmed, and the block's own indent goes.
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let head = line.trimmingCharacters(in: .whitespaces)
            if let start = open {
                if head.hasPrefix("```") {
                    let indent = body.filter { !$0.isEmpty }.map { $0.prefix { $0 == " " }.count }.min() ?? 0
                    let dedented = body.map { $0.isEmpty ? "" : String($0.dropFirst(indent)) }
                    examples.append(Example(
                        document: document,
                        line: start,
                        source: dedented.joined(separator: "\n")))
                    open = nil; body = []
                } else {
                    body.append(String(line))
                }
            } else if head == "```swift" {
                open = index + 1
            }
        }
        return examples
    }

    /// README followed by every handbook document in path order: docs and each
    /// of its topics' folders, the control dictionary's examples included - not
    /// the design notes, which hold no application code.
    static func documents() throws -> [(String, URL)] {
        var found = [("README.md", repository.appendingPathComponent("README.md"))]
        let directory = repository.appendingPathComponent("docs")
        var pending = [""]
        var names: [String] = []
        while let folder = pending.popLast() {
            let url = folder.isEmpty ? directory : directory.appendingPathComponent(folder)
            for name in try FileManager.default.contentsOfDirectory(atPath: url.path) {
                let relative = folder.isEmpty ? name : "\(folder)/\(name)"
                var isFolder: ObjCBool = false
                let path = url.appendingPathComponent(name).path
                if FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue {
                    if !["design", "assets"].contains(relative) { pending.append(relative) }
                } else if name.hasSuffix(".md") {
                    names.append(relative)
                }
            }
        }
        found += names.sorted().map { ("docs/\($0)", directory.appendingPathComponent($0)) }
        return found
    }

    /// The block as a compilable file: a function body, or file scope where
    /// the block holds what only a file can.
    static func wrap(_ example: Example) -> String {
        // `{ … }` in a listing means "whatever goes here" - a view, to the
        // compiler, which is what a builder, a page's `content` and a handler
        // all accept; an ellipsis anywhere else is the listing's own problem,
        // and it fails as it should.
        // A listing's own `import Foundation` - which an application may
        // write - is lifted to the head, where an import has to be.
        var lifted: [String] = []
        let kept = example.source.split(separator: "\n", omittingEmptySubsequences: false).filter { line in
            let head = line.trimmingCharacters(in: .whitespaces)
            if head.hasPrefix("import ") { lifted.append(head); return false }
            return true
        }
        let stripped = kept.joined(separator: "\n")
            .replacingOccurrences(of: "fileprivate ", with: "")
            .replacingOccurrences(of: "private ", with: "")
            .replacingOccurrences(of: "{ … }", with: "{ Text(\"…\") }")
        // The gallery's own module, for the listings that show the gallery's
        // code - its palette, its sample protocol. Testable, because the
        // gallery's types are internal, as an application's are; the guide's
        // own listings use the library's colors and never the gallery's.
        let imports = (["import StateUI", "@testable import GalleryUI"] + lifted).joined(separator: "\n") + "\n"
        if example.fileScope {
            return "\(imports)\n\(stripped)\n"
        }
        let indented = stripped.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : "    \($0)" }
            .joined(separator: "\n")
        return "\(imports)\n@MainActor func readmeExample() async throws {\n\(indented)\n}\n"
    }

    // MARK: - Running the compiler

    /// Where the build that made THIS test put the library's module, or nil.
    ///
    /// Beside the test bundle: in the folder the bundle stands in, where Swift
    /// Build puts every product (`out/Products/Debug`), or in a Modules folder
    /// there - inside the bundle too, where the bundle is the folder the test
    /// executable stands in. The listings are checked with the compiler running
    /// them, against what that compiler wrote: a walk of .build meets every
    /// triple built there, and an application's Android build writes its own
    /// module there with another compiler.
    static func builtModuleDirectory() -> URL? {
        let bundle = Bundle(for: DocumentationExamplesTests.self).bundleURL

        for folder in [bundle, bundle.deletingLastPathComponent()] {
            for modules in [folder, folder.appendingPathComponent("Modules")] {
                if FileManager.default.fileExists(
                    atPath: modules.appendingPathComponent("StateUI.swiftmodule").path) {
                    return modules
                }
            }
        }

        return nil
    }

    /// The checkout containing the README and the Gallery package.
    nonisolated private static var repository: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()    // GalleryTests
            .deletingLastPathComponent()    // Tests
            .deletingLastPathComponent()    // Gallery
            .deletingLastPathComponent()    // apps
            .deletingLastPathComponent()    // the repository
    }

    /// The SDK the toolchain compiles against on this host, where one is needed.
    static func sdkPath() throws -> String? {
        #if os(macOS)
        return try run("/usr/bin/xcrun", ["--show-sdk-path"])?.trimmingCharacters(in: .whitespacesAndNewlines)
        #else
        return nil
        #endif
    }

    /// Compiles one file as far as the compiler's own diagnostics go - through definite initialization, which a
    /// type-check alone never reaches; the compiler's output where it failed - its first `errorLines` errors - nil
    /// where it passed.
    nonisolated static func compile(
        _ file: URL, module: URL, sdk: String?, warningsAsErrors: Bool = false, errorLines: Int = 6,
        applicationSettings: Bool = false, capture: Bool = false
    ) -> String? {
        let sil = file.deletingPathExtension().appendingPathExtension("sil")
        var arguments = ["-emit-sil", "-o", sil.path, "-parse-as-library", "-I", module.path, file.path]
        if capture { arguments = ["-dump-ast", "-parse-as-library", "-I", module.path, file.path] }
        // Match the application package. Swift 5 mode accepts models that fail Swift 6 actor isolation.
        if applicationSettings {
            arguments += ["-swift-version", "6", "-enable-upcoming-feature", "NonisolatedNonsendingByDefault",
                          "-enable-upcoming-feature", "MemberImportVisibility"]
        }
        if warningsAsErrors { arguments.append("-warnings-as-errors") }
        // The host layer's C module stands in its sources, never in a build: named to the compiler as SwiftPM
        // names it to a dependent, or `import StateUITesting` misses it off Apple.
        let hostModuleMap = repository.appendingPathComponent("lib/StateUI/StateUI.Host/CStateUIHost/module.modulemap")
        arguments += ["-Xcc", "-fmodule-map-file=\(hostModuleMap.path)"]
        if let sdk { arguments += ["-sdk", sdk] }
        #if os(macOS)
        if applicationSettings, let sdk {
            // XCTest's framework and Swift module sit beside the SDKs in the platform's Developer folder.
            let developer = URL(fileURLWithPath: sdk).deletingLastPathComponent().deletingLastPathComponent()
            arguments += ["-F", developer.appendingPathComponent("Library/Frameworks").path,
                          "-I", developer.appendingPathComponent("usr/lib").path]
        }
        // This Mac at its own version: the compiler's default stands below the library's floor.
        let system = ProcessInfo.processInfo.operatingSystemVersion
        #if arch(arm64)
        let architecture = "arm64"
        #else
        let architecture = "x86_64"
        #endif
        arguments += ["-target", "\(architecture)-apple-macosx\(system.majorVersion).\(system.minorVersion)"]
        #elseif os(Windows)
        if applicationSettings, let modules = xctestModules() { arguments += ["-I", modules.path] }
        #endif
        // XCRUN ON A MAC, THE TOOL ITSELF EVERYWHERE ELSE. There is no
        // `/usr/bin/env` on Windows and Foundation's `Process` resolves
        // nothing itself - it opens exactly the path it is given - so a
        // launcher spelled the unix way answered `could not run swiftc`
        // for every listing, and the whole document went unchecked while
        // the suite went on running. Measured there: 132 listings, one
        // cause, and a document nobody was checking.
        #if os(macOS)
        let launcher = URL(fileURLWithPath: "/usr/bin/xcrun")
        arguments.insert("swiftc", at: 0)
        #else
        guard let launcher = onPath("swiftc") else {
            return "swiftc is not on PATH"
        }
        #endif
        let process = Process()
        process.executableURL = launcher
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return "could not run swiftc: \(error)" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if capture, process.terminationStatus == 0 {
            let keys = ReferenceCalls.symbols(in: String(decoding: data, as: UTF8.self))
            do { try Data(keys.utf8).write(to: file.appendingPathExtension("calls")) }
            catch { return "Could not capture example references: \(error)" }
        }
        guard process.terminationStatus != 0 else { return nil }
        let output = String(decoding: data, as: UTF8.self)
        // The listing's own line numbers, not the wrapper's: the body starts
        // three lines down and one indent in.
        return output
            .split(separator: "\n")
            .filter { $0.contains("error:") }
            .prefix(errorLines)
            .joined(separator: "\n")
    }

    #if os(Windows)
    /// The folder of XCTest's Swift module, which stands outside the SDK: in `Library/XCTest-<version>`, beside the
    /// `SDKs` folder `SDKROOT` points into. SwiftPM names it to a test target, and nobody names it to `swiftc`.
    nonisolated static func xctestModules() -> URL? {
        guard let sdk = ProcessInfo.processInfo.environment["SDKROOT"] else { return nil }
        let library = URL(fileURLWithPath: sdk).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Library")
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: library.path)) ?? []
        return versions.filter { $0.hasPrefix("XCTest-") }.max()
            .map { library.appendingPathComponent("\($0)/usr/lib/swift/windows") }
    }
    #endif

    /// Where a tool of the toolchain is, by the same PATH a shell would search.
    ///
    /// Foundation's `Process` opens exactly the path it is handed, so the tool
    /// has to be found before it can be run - and the spelling differs: an
    /// executable is `swiftc.exe` on Windows and `swiftc` everywhere else.
    nonisolated static func onPath(_ name: String) -> URL? {
        #if os(Windows)
        let divider: Character = ";"
        let spellings = [name + ".exe", name]
        #else
        let divider: Character = ":"
        let spellings = [name]
        #endif

        // WINDOWS SPELLS IT `Path`, and Foundation's environment is a Swift
        // dictionary - case-sensitive - over a block whose names are not. So
        // `environment["PATH"]` is nil there and every listing failed with
        // "swiftc is not on PATH" while the compiler stood in that very
        // directory (measured 2026-09-07: 143 of them).
        let environment = ProcessInfo.processInfo.environment
        let path = environment["PATH"]
            ?? environment.first { $0.key.lowercased() == "path" }?.value
            ?? ""

        for directory in path.split(separator: divider) {
            for spelling in spellings {
                let tool = URL(fileURLWithPath: String(directory))
                    .appendingPathComponent(spelling)

                if FileManager.default.fileExists(atPath: tool.path) {
                    return tool
                }
            }
        }

        return nil
    }

    private static func run(_ launcher: String, _ arguments: [String]) throws -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launcher)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
