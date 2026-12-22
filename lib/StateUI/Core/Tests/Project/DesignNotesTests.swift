// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// The code says what a declaration is; `docs/design/` says why.
/// Design: docs/design/README.md#the-golden-rule
@MainActor
final class DesignNotesTests: XCTestCase {
    /// The directories that keep the golden rule, relative to the repository: StateUI's, every backend's and
    /// the `stateui` tool's.
    private static var held: [String] {
        [
            "lib/StateUI/StateUI.Host/Sources", "lib/StateUI/Core/Sources/Types", "lib/StateUI/Core/Sources/Contracts",
            "lib/StateUI/Core/Sources/Core", "lib/StateUI/Core/Sources/Views", "lib/StateUI/Foundation/Sources",
            "lib/StateUI/StateUI.Apple/Sources", "lib/StateUI/StateUI.AppKit/Sources",
            "lib/StateUI/StateUI.UIKit/Sources", "lib/StateUI/StateUI.Android/Sources",
            "lib/StateUI/StateUI.WinUI/Sources", "lib/StateUI/StateUI.GTK/Sources", "lib/StateUI/StateUI.Web/Sources",
            "lib/StateUI/StateUI.Conformance/Sources", "tools/StateUI.CLI/Sources",
        ] + backendSources
    }

    /// The `Sources` of each backend under `lib/Backends`.
    private static var backendSources: [String] {
        let files = FileManager.default
        let backends = SourceTree.repository.appendingPathComponent("lib/Backends")
        return ((try? files.contentsOfDirectory(atPath: backends.path)) ?? []).sorted()
            .map { "lib/Backends/\($0)/Sources" }
            .filter { files.fileExists(atPath: SourceTree.repository.appendingPathComponent($0).path) }
    }

    /// The library's guards read every module of it: the core, the host layer and the foundation under them - a
    /// rule about the library holds nowhere it does not look.
    func testTheGuardsReadEveryModuleOfTheLibrary() throws {
        XCTAssertTrue(try SourceTree.allSources().contains { $0.path == "StateUIFoundation/ThreadNumber.swift" })
        XCTAssertTrue(try SourceTree.testSources().contains { $0.path.hasPrefix("StateUIFoundationTests/") })
        XCTAssertTrue(Self.held.contains("lib/StateUI/Foundation/Sources"))
    }

    /// Every backend is held, so a new one keeps the rule from its first source.
    func testEveryBackendsSourcesAreHeld() {
        XCTAssertTrue(Self.held.contains("lib/Backends/WebView.GTK/Sources"))
        XCTAssertTrue(Self.held.contains("lib/Backends/WebView.WinUI/Sources"))
    }

    /// Every `Design:` reference in a source names a note and a heading that exist.
    func testEveryDesignReferenceResolves() throws {
        let reference = try NSRegularExpression(pattern: #"Design: (docs/design/[\w./-]+\.md)#([a-z0-9-]+)"#)
        var sources = try SourceTree.allSources().map { ("lib/StateUI/Core/Sources/\($0.path)", $0.text) }
        sources += try SourceTree.runtimeSources().map { ("lib/StateUI/\($0.path)", $0.text) }
        sources += try SourceTree.testSources().map { ($0.path, $0.text) }
        sources += try SourceTree.backendSources()
        let tools = SourceTree.repository.appendingPathComponent("tools/StateUI.CLI/Sources")
        for path in try SourceTree.files(under: tools, entering: { _ in true }) where path.hasSuffix(".swift") {
            let text = try String(contentsOf: tools.appendingPathComponent(path), encoding: .utf8)
            sources.append(("tools/StateUI.CLI/Sources/\(path)", text))
        }
        var read = 0
        var broken: [String] = []

        for (path, text) in sources {
            for match in reference.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let note = Range(match.range(at: 1), in: text),
                      let section = Range(match.range(at: 2), in: text)
                else { continue }
                read += 1
                let file = SourceTree.repository.appendingPathComponent(String(text[note]))
                let headings = (try? String(contentsOf: file, encoding: .utf8)).map(Self.anchors) ?? []
                if !headings.contains(String(text[section])) {
                    broken.append("\(path): \(text[note])#\(text[section])")
                }
            }
        }

        XCTAssertGreaterThan(read, 5, "the scan read almost no reference")
        XCTAssertEqual(broken, [], "a reference names a note or a section that does not exist")
    }

    /// In every held directory, comments stay under 30% of each file's lines - or within eight lines, where 30% is
    /// fewer.
    func testTheHeldSourcesKeepTheGoldenRule() throws {
        var over: [String] = []

        for directory in Self.held {
            let root = SourceTree.repository.appendingPathComponent(directory)
            let files = try SourceTree.files(under: root, entering: { _ in true }).filter { $0.hasSuffix(".swift") }
            XCTAssertFalse(files.isEmpty, "\(directory) holds no source")

            for file in files {
                let text = try String(contentsOf: root.appendingPathComponent(file), encoding: .utf8)
                let (comments, lines) = Self.measure(text)
                if !Self.keepsTheRule(comments: comments, lines: lines) {
                    over.append("\(directory)/\(file): \(comments) of \(lines)")
                }
            }
        }

        XCTAssertEqual(
            over, [], "comments pass eight lines and reach 30% of these files; the reasons belong in docs/design")
    }

    /// A SHORT FILE STILL SAYS ITS MINIMUM: eight lines of comments stand in a file of any length; past eight they
    /// stay under 30% of its lines.
    func testAShortFileKeepsEightLinesOfComments() {
        XCTAssertTrue(Self.keepsTheRule(comments: 8, lines: 12))
        XCTAssertTrue(Self.keepsTheRule(comments: 8, lines: 25))
        XCTAssertFalse(Self.keepsTheRule(comments: 9, lines: 25), "past eight, and over 30%")
        XCTAssertFalse(Self.keepsTheRule(comments: 9, lines: 30), "30% reached")
        XCTAssertTrue(Self.keepsTheRule(comments: 9, lines: 31))
        XCTAssertTrue(Self.keepsTheRule(comments: 0, lines: 0), "a file of public documentation alone")
    }

    /// The comment lines a file of any length may hold.
    static let floor = 8

    /// Whether `comments` of `lines` - both as `measure` counts them - keep the golden rule.
    static func keepsTheRule(comments: Int, lines: Int) -> Bool {
        comments <= floor || comments * 10 < lines * 3
    }

    /// The anchors of a note's headings: lowercase, letters and digits, one hyphen per gap.
    static func anchors(_ note: String) -> Set<String> {
        var found: Set<String> = []
        for line in note.split(separator: "\n") where line.hasPrefix("#") {
            let heading = line.drop { $0 == "#" }.lowercased()
            var anchor = ""
            for character in heading {
                if character.isLetter || character.isNumber {
                    anchor.append(character)
                } else if character == " " || character == "-", !anchor.isEmpty, anchor.last != "-" {
                    anchor.append("-")
                }
            }
            if anchor.last == "-" { anchor.removeLast() }
            found.insert(anchor)
        }
        return found
    }

    /// Counted comment lines and counted lines, the license header aside. What the editor shows on `.` is
    /// not counted: the `///` above a public declaration, an enum case, or a member of a public protocol or extension.
    static func measure(_ text: String) -> (comments: Int, lines: Int) {
        var lines = text.components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        let trimmed = lines.drop { $0.hasPrefix("// SPDX-") }.map { $0.trimmingCharacters(in: .whitespaces) }
        let comment = commentLines(trimmed)
        let inPublicBody = membersOfPublicBodies(trimmed, comment: comment)
        var exempt = Set<Int>()
        var index = 0

        while index < trimmed.count {
            guard trimmed[index].hasPrefix("///") else { index += 1; continue }
            var end = index
            while end < trimmed.count, trimmed[end].hasPrefix("///") { end += 1 }
            var target = end
            while target < trimmed.count, trimmed[target].hasPrefix("@"), !isPublic(trimmed[target]),
                  !trimmed[target].hasPrefix("@_spi") { target += 1 }
            let declaration = target < trimmed.count ? trimmed[target] : ""
            if isPublic(declaration) || declaration.hasPrefix("case ") || inPublicBody.contains(target) {
                exempt.formUnion(index..<end)
            }
            index = end
        }

        let comments = comment.indices.filter { comment[$0] && !exempt.contains($0) }.count
        return (comments, trimmed.count - exempt.count)
    }

    /// Whether each line is a comment: `//`, `///`, or inside `/* */`.
    private static func commentLines(_ lines: [String]) -> [Bool] {
        var inBlock = false
        return lines.map { line in
            if inBlock {
                if line.contains("*/") { inBlock = false }
                return true
            }
            if line.hasPrefix("/*") {
                inBlock = !line.dropFirst(2).contains("*/")
                return true
            }
            return line.hasPrefix("//")
        }
    }

    /// The lines declared directly in a public protocol or a public extension, public without saying so.
    private static func membersOfPublicBodies(_ lines: [String], comment: [Bool]) -> Set<Int> {
        var members = Set<Int>()
        var depth = 0
        var bodies: [Int] = []

        for (number, line) in lines.enumerated() {
            if let body = bodies.last, body == depth { members.insert(number) }
            guard !comment[number] else { continue }
            let code = codePart(line)
            let opens = code.filter { $0 == "{" }.count
            if opens > 0, isPublic(line),
               line.range(of: #"\b(protocol|extension)\b"#, options: .regularExpression) != nil {
                bodies.append(depth + 1)
            }
            depth += opens - code.filter { $0 == "}" }.count
            while let body = bodies.last, body > depth { bodies.removeLast() }
        }
        return members
    }

    /// A line's code without a trailing comment or the contents of its strings, for counting braces.
    private static func codePart(_ line: String) -> String {
        var code = ""
        var inString = false
        var escaped = false
        var previous: Character?

        for character in line {
            if inString {
                if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { inString = false }
            } else if character == "\"" {
                inString = true
            } else if character == "/", previous == "/" {
                code.removeLast()
                break
            } else {
                code.append(character)
            }
            previous = character
        }
        return code
    }

    private static func isPublic(_ line: String) -> Bool {
        (" " + line).range(of: #"\spublic[\s(]|^\s*(override\s+)?open\s"#, options: .regularExpression) != nil
    }

    /// A name the core's notes write is one the library's sources hold: a source renamed or moved out takes its name out
    /// of the notes with it.
    func testTheCoresNotesNameWhatTheSourcesHold() throws {
        // Names of the language's, an engine's and a toolkit's own, and an example's.
        let others: Set = ["ContentHolder", "RangeError", "RatingBarProperties", "ToolTipService", "dispatchMain",
                           "restoreLayout", "TestElement"]
        var held: Set<Substring> = []
        let sources = try SourceTree.allSources().map(\.text) + SourceTree.runtimeSources().map(\.text)
            + SourceTree.testSources().map(\.text)
        let isWord = { (character: Character) in character.isLetter || character.isNumber || character == "_" }
        for text in sources { held.formUnion(text.split { !isWord($0) }) }

        var unheld: [String] = []
        for directory in ["docs/design/core", "docs/design/views"] {
            let root = SourceTree.repository.appendingPathComponent(directory)
            for note in SourceTree.files(under: root).sorted() where note.hasSuffix(".md") {
                let text = try String(contentsOf: root.appendingPathComponent(note), encoding: .utf8)
                for span in text.matches(of: /`([^`\n]+)`/) {
                    for word in span.1.split(whereSeparator: { !isWord($0) })
                    where word.contains(/[a-z][A-Z]/) && !held.contains(word) && !others.contains(String(word)) {
                        unheld.append("\(directory)/\(note): \(word)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(held.count, 5_000, "the walk read almost no source")
        XCTAssertEqual(unheld, [], "a note names what no source holds")
    }

    /// EVERY MEMBER A NOTE NAMES OF A TYPE OF THE LIBRARY STANDS IN A SOURCE: `Type.member(label:)` in a note, its type
    /// declared here, names a word and labels some source holds - so a member renamed or gone leaves no note behind.
    func testEveryMemberANoteNamesOfALibrarysTypeStands() throws {
        let library = SourceTree.repository.appendingPathComponent("lib/StateUI")
        let texts = try SourceTree.files(under: library, entering: SourceTree.entersSources)
            .filter { $0.hasSuffix(".swift") }
            .map { try String(contentsOf: library.appendingPathComponent($0), encoding: .utf8) }
        let declared = try NSRegularExpression(pattern: #"\b(?:class|struct|enum|protocol|actor|typealias)\s+([A-Z]\w+)"#)
        let named = try NSRegularExpression(pattern: #"`([A-Z]\w+)\.\s*([a-z]\w*)(?:\(([^)`]*)\))?`"#)
        var types: Set<Substring> = []
        var words: Set<Substring> = []
        for text in texts {
            for match in declared.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let type = Range(match.range(at: 1), in: text) { types.insert(text[type]) }
            }
            words.formUnion(text.split(whereSeparator: Self.partsWords))
        }
        let notes = SourceTree.repository.appendingPathComponent("docs/design")
        var gone: [String] = []
        for file in try SourceTree.files(under: notes, entering: { _ in true }).sorted() where file.hasSuffix(".md") {
            let text = try String(contentsOf: notes.appendingPathComponent(file), encoding: .utf8)
            for match in named.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let whole = Range(match.range, in: text), let type = Range(match.range(at: 1), in: text),
                      let member = Range(match.range(at: 2), in: text), types.contains(text[type]) else { continue }
                let labels = Range(match.range(at: 3), in: text).map { text[$0].split(whereSeparator: Self.partsWords) } ?? []
                if !([text[member]] + labels).allSatisfy(words.contains) { gone.append("\(file): \(text[whole])") }
            }
        }
        XCTAssertEqual(gone, [], "members no source holds")
    }

    private static func partsWords(_ character: Character) -> Bool {
        !character.isLetter && !character.isNumber && character != "_"
    }
}
