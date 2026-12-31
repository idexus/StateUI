// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Everything an author can reach has something to say about itself.
//
// An author should never have to guess what a name means: the doc comment on a
// declaration is what an author sees while typing, and it is where this
// library explains itself. A doc comment is the one part of a library nothing
// else fails without - which is exactly why it needs a test rather than a
// habit.
//
// A regex over source code is a poor way to know anything, and this is the
// second place it earns its keep, for the reason SourceTree.propertyKeys does: it
// is a TEST reading the library beside it, it runs nowhere near anything the
// library does, and a declaration it fails to recognize is one nobody is asked
// to document - never a false failure.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class DocumentationTests: XCTestCase {
    /// Names every public declaration with no `///` above it.
    ///
    /// Public, because that is the surface an application writes against. What is
    /// internal to the library is documented too - it is how the next session
    /// reads the differ - but only this can be insisted on without the rule
    /// turning into a demand for a comment on every `var copy = self`.
    func testEveryPublicApiIsDocumented() throws {
        var undocumented: [String] = []
        var read = 0

        for source in try SourceTree.allSources() {
            let lines = source.text.components(separatedBy: "\n")

            for (index, line) in lines.enumerated() where isPublicDeclaration(line) {
                read += 1

                if !isDocumented(lines, above: index) {
                    undocumented.append("\(source.path):\(index + 1)  \(line.trimmed)")
                }
            }
        }

        XCTAssertGreaterThan(read, 1600, "the scan read almost nothing")
        XCTAssertEqual(undocumented, [], """
            These are public and say nothing about themselves:

            \(undocumented.joined(separator: "\n"))

            Write a `///` above each - what it does, the way its neighbors do.
            That comment is what an author sees while typing, and it is the
            only place this library explains itself.
            """)
    }

    // MARK: - Reading a declaration

    /// Whether a line declares something an application can reach.
    ///
    /// Deliberately narrow: it looks for `public` on a line that starts a
    /// declaration, and nothing cleverer. A continuation line of a multi-line
    /// signature carries no keyword and is therefore not one of these, which is
    /// what keeps the check off the middle of an argument list.
    private func isPublicDeclaration(_ line: String) -> Bool {
        // An `open` declaration is public, and overridable outside the module besides.
        var text = line.trimmed
        for (open, publicly) in [("open ", "public "), ("override open ", "override public ")] where text.hasPrefix(open) {
            text = publicly + text.dropFirst(open.count)
        }

        guard text.hasPrefix("public ") || text.contains(" public ") else { return false }

        // THE MODIFIERS BETWEEN `public` AND THE KEYWORD ARE TAKEN OUT FIRST.
        // Matching `"public func "` as a substring meant `public static func`,
        // `public final class` and `nonisolated(nonsending) public func` were
        // not declarations at all as far as this test was concerned - 186 of
        // them, including every named color, every `Draw` factory, every
        // `move(to:)` and all three arranged-list initializers. They are all
        // documented today, which is the only reason this was a latent hole
        // rather than a live one.
        var head = text

        for modifier in ["static ", "final ", "class ", "convenience ", "indirect ",
                         "mutating ", "nonmutating ", "override ", "required ",
                         "nonisolated(nonsending) ", "nonisolated(unsafe) ",
                         "nonisolated ", "@discardableResult "] {
            head = head.replacingOccurrences(of: "public \(modifier)", with: "public ")
        }

        for keyword in ["func ", "var ", "let ", "init(", "init?(", "init<",
                        "subscript", "struct ", "enum ", "class ", "actor ",
                        "protocol ", "typealias ", "macro "] {
            if head.contains("public \(keyword)") || head.hasPrefix(keyword) {
                return true
            }
        }

        return false
    }

    /// EVERY CASE OF A PUBLIC ENUM, which the check above cannot see: a case
    /// carries no `public` of its own, it inherits the enum's.
    ///
    /// Every case gets a `///` of its own - `.fit` against `.fill`
    /// is exactly the choice a list of bare names cannot help with. A case on
    /// the same line as others (`case a, b`) is one declaration and needs one
    /// comment.
    func testEveryPublicEnumCaseIsDocumented() throws {
        var undocumented: [String] = []
        var read = 0

        for source in try SourceTree.allSources() {
            let lines = source.text.components(separatedBy: "\n")
            var depth = 0
            var body: Int?

            for (index, line) in lines.enumerated() {
                let text = line.trimmed

                // AT THE ENUM'S OWN DEPTH AND NOWHERE ELSE. A `case` one level
                // deeper is a switch arm inside a computed property - the enum's
                // own `memberValue` is full of them - and reading those as
                // declarations asks for a doc comment on every branch.
                if let inside = body, depth == inside, text.hasPrefix("case ") {
                    read += 1

                    if !isDocumented(lines, above: index) {
                        undocumented.append("\(source.path):\(index + 1)  \(text)")
                    }
                }

                if body == nil, isPublicDeclaration(line), text.contains("enum ") {
                    body = depth + line.filter { $0 == "{" }.count
                }

                depth += line.filter { $0 == "{" }.count
                depth -= line.filter { $0 == "}" }.count

                if let inside = body, depth < inside { body = nil }
            }
        }

        XCTAssertGreaterThan(read, 170, "the scan read almost nothing")
        XCTAssertEqual(undocumented, [], """
            These enum cases are public and say nothing about themselves:

            \(undocumented.joined(separator: "\n"))

            A bare list of names cannot tell an author which case they want. \
            Write a `///` above each, the way its neighbors have one.
            """)
    }

    /// THE LIBRARY DECLARES NO `public extension`: a member inside one is
    /// public without saying so, and the first check - which reads the word -
    /// would never ask it for a `///`. So every public member says `public`
    /// itself, where that check sees it. The hosts' vocabulary sits in
    /// `@_spi(Host) public extension` blocks: the host SPI, not the surface an
    /// application writes against.
    func testTheLibraryDeclaresNoPublicExtension() throws {
        var found: [String] = []

        for source in try SourceTree.allSources() {
            for (index, line) in source.text.components(separatedBy: "\n").enumerated()
            where line.trimmed.hasPrefix("public extension ") {
                found.append("\(source.path):\(index + 1)  \(line.trimmed)")
            }
        }

        XCTAssertEqual(found, [], "a public extension publishes its members without saying so - "
            + "write `public` on each member instead")
    }

    /// A BUTTON'S LONG ACTION IS A NAMED FUNCTION: in an example, a button's action that runs past its initializer's
    /// line and is followed by modifiers is a function of its own passed as `action:` - the modifiers then read as
    /// the button's, never as the action's tail. Read where the reader meets code: the handbook's examples, the
    /// examples in `///`, and the Gallery's listings.
    /// Design: docs/design/views/builders.md#a-buttons-action
    func testAButtonsLongActionFollowedByModifiersIsANamedFunction() throws {
        var blocks: [(place: String, lines: [String])] = []
        let docs = SourceTree.repository.appendingPathComponent("docs")
        var handbook = try SourceTree.files(under: docs, entering: { _ in true })
            .filter { $0.hasSuffix(".md") }.map { docs.appendingPathComponent($0) }
        handbook.append(SourceTree.repository.appendingPathComponent("README.md"))
        for file in handbook {
            let text = try String(contentsOf: file, encoding: .utf8)
            for block in text.components(separatedBy: "```swift").dropFirst() {
                let code = block.components(separatedBy: "```").first ?? ""
                blocks.append((file.lastPathComponent, code.components(separatedBy: "\n")))
            }
        }
        for source in try SourceTree.allSources() {
            var inside = false, lines: [String] = []
            for line in source.text.components(separatedBy: "\n") {
                let trimmed = line.trimmed
                guard trimmed.hasPrefix("///") else { continue }
                let said = String(trimmed.dropFirst(3))
                if said.trimmed.hasPrefix("```") {
                    if inside { blocks.append((source.path, lines)) }
                    inside.toggle()
                    lines = []
                } else if inside {
                    lines.append(said)
                }
            }
        }
        let listings = SourceTree.repository.appendingPathComponent("apps/Gallery/Sources/Gallery/Listings.swift")
        blocks.append(("Listings.swift", try String(contentsOf: listings, encoding: .utf8).components(separatedBy: "\n")))

        var long: [String] = []
        for (place, lines) in blocks {
            for (index, line) in lines.enumerated() where line.firstMatch(of: /\bButton\(.*\)\s*\{\s*$/) != nil
                && !line.contains("action:") {
                // The action's closing brace, then what follows it: on its line, else on the next.
                var depth = 0, end = index
                for (offset, each) in lines[index...].enumerated() {
                    depth += each.filter { $0 == "{" }.count - each.filter { $0 == "}" }.count
                    if depth <= 0 { end = index + offset; break }
                }
                guard end > index else { continue }
                let after = String(lines[end].trimmed.drop { $0 == "}" || $0 == ")" })
                let next = lines.dropFirst(end + 1).first { !$0.trimmed.isEmpty }?.trimmed ?? ""
                if after.hasPrefix(".") || (after.isEmpty && next.hasPrefix(".")) {
                    long.append("\(place): \(line.trimmed)")
                }
            }
        }

        XCTAssertGreaterThan(blocks.count, 100, "the scan read the examples")
        XCTAssertEqual(long, [], "a long action followed by modifiers is a named function passed as `action:`")
    }

    /// A handbook example imports Apple's Foundation only for a type of it: the C library's maths is
    /// `import StateUIFoundation`, and Foundation on Windows ships its ICU beside the application for one `sin`.
    func testAnExampleImportsFoundationOnlyForItsTypes() throws {
        let types = /\b(Date|URL|Data|JSON\w+|Calendar|Locale|TimeZone|ProcessInfo|FileManager|UUID|Bundle|\w+Formatter|CharacterSet|Measurement|Notification\w*)\b/
        var needless: [String] = []
        var read = 0
        let docs = SourceTree.repository.appendingPathComponent("docs")
        var files = try SourceTree.files(under: docs, entering: { _ in true })
            .filter { $0.hasSuffix(".md") }.map { docs.appendingPathComponent($0) }
        files.append(SourceTree.repository.appendingPathComponent("README.md"))

        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for block in text.components(separatedBy: "```swift").dropFirst() {
                let code = block.components(separatedBy: "```").first ?? ""
                guard code.contains("\nimport Foundation\n") else { continue }
                read += 1
                if code.firstMatch(of: types) == nil {
                    needless.append("\(file.lastPathComponent): \(code.prefix(60).replacingOccurrences(of: "\n", with: " "))")
                }
            }
        }

        XCTAssertGreaterThan(read, 0, "the scan read no example importing Foundation")
        XCTAssertEqual(needless, [], "import StateUIFoundation for the C library; Foundation only for its types")
    }

    /// Each closure of a view written with two or more stands on lines of its own - `Button {`, the action, `} label: {`,
    /// the label, `}` - in every example, sample and application: two in one line hide each other. An empty first one stays
    /// where it is, and so do a sketch eliding its closures, a view named in a sentence, and `convert { … } back: { … }`, an argument and no view.
    func testEachClosureOfAViewStandsOnLinesOfItsOwn() throws {
        let named = /\} (?:label|content|destination|detail|placements): \{/
        let alone = /(?:.*\{\}|\}) (?:label|content|destination|detail|placements): \{(?: .* in)?/
        var crowded: [String] = []
        var read = 0
        let enters = { (each: String) in
            SourceTree.entersSources(each) && !each.hasSuffix("Tests") && !each.hasSuffix("Testing") && !each.hasSuffix("Conformance")
        }
        for root in ["lib", "apps", "docs", "README.md", "CHANGELOG.md"].map({ SourceTree.repository.appendingPathComponent($0) }) {
            let names = root.pathExtension == "md" ? [""] : try SourceTree.files(under: root, entering: enters)
                .filter { $0.hasSuffix(".swift") || $0.hasSuffix(".md") }
            for name in names {
                let file = name.isEmpty ? root : root.appendingPathComponent(name)
                for (place, line) in try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated()
                where line.firstMatch(of: named) != nil && !line.contains("…") && !line.contains("`") {
                    read += 1
                    let code = line.trimmingCharacters(in: ["/", " "])
                    if code.wholeMatch(of: alone) == nil { crowded.append("\(file.lastPathComponent):\(place + 1): \(code)") }
                }
            }
        }

        XCTAssertGreaterThan(read, 100, "the scan read the views written with several closures")
        XCTAssertEqual(crowded, [], "each closure of a view stands on lines of its own")
    }

    /// An example that writes its imports writes every one it needs: `StateUI` where it describes an interface, and
    /// `StateUIFoundation` where it calls the C library, imports written or none. An example that writes none is of a
    /// file that imports `StateUI`, as the handbook's first page says, and shows no arithmetic.
    func testAnExampleWritesTheImportsItNeeds() throws {
        let interface = /\bView\b|\bScene\b|\bApplication\b|@State\b|@Binding\b|\b[HVZ]Stack\b/
        let arithmetic = /(?:^|[^\w.])(?:atan2|cos|exp|exp2|hypot|log|log2|sin|sqrt|tan|pow)\(/
        var missing: [String] = []
        var read = 0
        let docs = SourceTree.repository.appendingPathComponent("docs")
        var files = try SourceTree.files(under: docs, entering: { $0 != "design" })
            .filter { $0.hasSuffix(".md") }.map { docs.appendingPathComponent($0) }
        files.append(SourceTree.repository.appendingPathComponent("README.md"))

        for file in files {
            for block in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "```swift\n").dropFirst() {
                let code = block.components(separatedBy: "```").first ?? ""
                let imports = Set(code.split(separator: "\n").filter { $0.hasPrefix("import ") }.map { $0.dropFirst(7) })
                let place = "\(file.lastPathComponent): \(code.prefix(60).replacingOccurrences(of: "\n", with: " "))"
                read += imports.isEmpty ? 0 : 1
                if !imports.isEmpty, !imports.contains("StateUI"), code.firstMatch(of: interface) != nil {
                    missing.append("StateUI - \(place)")
                }
                if imports.isDisjoint(with: ["StateUIFoundation", "Foundation"]), code.firstMatch(of: arithmetic) != nil {
                    missing.append("StateUIFoundation - \(place)")
                }
            }
        }

        XCTAssertGreaterThan(read, 20, "the scan read the examples writing their imports")
        XCTAssertEqual(missing, [], "an example copied into a file compiles there")
    }

    /// AN AWAITED MOVEMENT AWAITS ITS RESULT. `move(to:)` starts the movement and answers at once, so an example
    /// awaiting the call alone waits for nothing; its `.result()` is what waits. Code hears that as a warning, so
    /// what is read here is what no compiler reads: comments in every source and the handbook's text.
    func testAnExampleAwaitingAMovementAwaitsItsResult() throws {
        var unawaited: [String] = []
        var read = 0
        let roots = ["lib", "editors", "docs", "apps"].map { SourceTree.repository.appendingPathComponent($0) }
        var files = [SourceTree.repository.appendingPathComponent("README.md")]

        for root in roots {
            files += try SourceTree.files(under: root, entering: SourceTree.entersSources)
                .filter { $0.hasSuffix(".swift") || $0.hasSuffix(".md") }
                .map { root.appendingPathComponent($0) }
        }

        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)

            for passage in passages(of: text, markdown: file.pathExtension == "md") {
                for match in passage.ranges(of: /await\s+[^\s`]+\.move\(/) {
                    read += 1
                    let rest = passage[afterParentheses(in: passage, from: match.upperBound)...]

                    if !rest.hasPrefix(".result()") {
                        unawaited.append("\(file.lastPathComponent): \(passage[match.lowerBound...].prefix(70))")
                    }
                }
            }
        }

        XCTAssertGreaterThan(files.count, 1000, "the walk read almost nothing")
        XCTAssertGreaterThan(read, 3, "the scan found almost no awaited movement")
        XCTAssertEqual(unawaited, [], "an awaited movement waits for nothing - await its .result()")
    }

    /// The text a reader reads in a file: a handbook page whole, a source's runs of comment lines each as one line.
    private func passages(of text: String, markdown: Bool) -> [String] {
        let lines = text.components(separatedBy: "\n")
        if markdown { return [lines.joined(separator: " ")] }

        var found: [String] = []
        var run: [String] = []

        for line in lines + [""] {
            let text = line.trimmed
            if text.hasPrefix("//") {
                run.append(String(text.drop(while: { $0 == "/" })))
            } else if !run.isEmpty {
                found.append(run.joined(separator: " "))
                run = []
            }
        }

        return found
    }

    /// Where the parentheses opened just before `start` close.
    private func afterParentheses(in text: String, from start: String.Index) -> String.Index {
        var depth = 1
        var index = start

        while index < text.endIndex, depth > 0 {
            if text[index] == "(" { depth += 1 }
            if text[index] == ")" { depth -= 1 }
            index = text.index(after: index)
        }

        return index
    }

    /// Whether the lines above a declaration document it.
    ///
    /// Attributes sit between a doc comment and what it describes -
    /// `@propertyWrapper`, `@_cdecl` - so they are stepped over. Anything else
    /// ends the search: a blank line, a `//` note, the brace above.
    private func isDocumented(_ lines: [String], above index: Int) -> Bool {
        var cursor = index - 1
        var open = 0

        while cursor >= 0 {
            let text = lines[cursor].trimmed

            // An attribute written over several lines - a spelled-out
            // `@available` message - puts its own last line straight above the
            // declaration, so the `@` is further up than the line before it.
            // Read upwards until the parentheses balance and the attribute's
            // first line is in hand.
            if open > 0 {
                open += text.filter { $0 == ")" }.count
                open -= text.filter { $0 == "(" }.count

                // Balanced again, so this line opened whatever ended above the
                // declaration. Only an ATTRIBUTE may be walked past: anything
                // else there is code, and the `///` further up belongs to it.
                if open == 0 && !text.hasPrefix("@") { return false }

                cursor -= 1
                continue
            }

            if text.hasPrefix("///") { return true }
            // An attribute alone on its line is walked past; a line that begins with one and declares - a type's
            // `@_spi(Host) public struct … {` - is the declaration above, whose `///` is its own.
            if text.hasPrefix("@"), !text.hasSuffix("{"), !isPublicDeclaration(text) { cursor -= 1; continue }

            if text.hasSuffix(")") {
                open = 1
                cursor -= 1
                continue
            }

            return false
        }

        return false
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespaces)
    }
}
