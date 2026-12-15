// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The shape of a composed view.
//
// A `View` is what a piece of interface IS in this library, and the
// question every one of them answers is: how does a caller configure it? The
// library answers with MODIFIERS - `CarouselView(cards).position($x)`
// - which is the same answer every control gives, because the rule is written
// down for controls: only the value that gives a control its purpose goes in
// the initializer.
//
// The gallery is held to the same answer as the library, because the app
// exists to show the library how to be written: a composed view configured
// through memberwise initializer arguments - `Card(title:summary:icon:action:)`
// - would teach a second answer to that one question, in the very place an
// author copies from.
//
// The line between the two is MECHANICAL, which is what makes it checkable: a
// stored property with a DEFAULT is one a caller may leave out, which is the
// definition of configuration; one without a default is the view's purpose and
// the initializer is where it belongs. So configuration is `private` with a
// modifier over it, and the memberwise initializer is not a configuration door.
//
// The same for an explicit initializer's parameters: a defaulted parameter is
// the same door with the same knob on it, so an optional argument is a second
// initializer delegating to the first - `GeometryReader` carries that pair.

import Foundation
import XCTest

@_spi(Host) @testable import StateUI

@MainActor
final class CompositionTests: XCTestCase {
    /// What every composed view is checked for: nothing a caller may leave out
    /// is reachable through its initializer.
    ///
    /// Both halves of the repository, because the rule is one rule - the
    /// library's own composed views and every view an application declares.
    /// The property named `node` is exempt: it is `Element`'s
    /// requirement, not a caller's knob.
    func testAComposedViewTakesNoConfigurationInItsInitializer() throws {
        var checked = 0
        var offenders: [String] = []

        for view in try composedViews() {
            checked += 1

            for property in view.storedPropertiesWithDefaults where property.name != "node" {
                offenders.append(
                    "\(view.file): \(view.name).\(property.name) is a defaulted stored property "
                        + "that is not private, so it is a memberwise initializer argument. "
                        + "Make it private and give it a modifier returning Self.")
            }

            for parameter in view.defaultedInitParameters {
                offenders.append(
                    "\(view.file): \(view.name).init has a defaulted parameter '\(parameter)'. "
                        + "A value a caller may leave out is a modifier, or a second "
                        + "initializer delegating to this one - see GeometryReader.")
            }
        }

        XCTAssertGreaterThan(
            checked, 40,
            "the scanner found almost no composed views - it has stopped reading the sources.")

        XCTAssertEqual(
            offenders, [],
            "a composed view is configured by modifiers, never by initializer arguments:\n"
                + offenders.joined(separator: "\n"))
    }

    /// And the other half of the same rule: a view that takes configuration
    /// has somewhere to put it, so every carousel view with private
    /// configuration offers a modifier for it.
    ///
    /// Weaker than it sounds and deliberately so - it counts modifiers rather
    /// than matching them to properties, because a modifier may set two fields
    /// at once. What it catches is the shape that would otherwise pass the test
    /// above by hiding a knob nobody can turn.
    func testAViewWithPrivateConfigurationOffersModifiersForIt() throws {
        var offenders: [String] = []

        for view in try composedViews() where view.file.hasPrefix("apps/") {
            let configuration = view.privateConfiguration.filter { $0 != "node" }

            if !configuration.isEmpty, view.modifierNames.isEmpty {
                offenders.append(
                    "\(view.file): \(view.name) keeps \(configuration.joined(separator: ", ")) "
                        + "and offers no modifier returning Self, so nothing can set it.")
            }
        }

        XCTAssertEqual(offenders, [], offenders.joined(separator: "\n"))
    }

    // MARK: - Reading the sources

    /// One type declaration, as much of it as this test needs.
    private struct ComposedView {
        /// What it is called.
        let name: String

        /// Where it is, relative to the repository - so a failure names a path
        /// that can be opened.
        let file: String

        /// The declaration's own lines, nested types and function bodies left
        /// out: only what is written directly in the type.
        let lines: [String]

        /// The whole body, for reading an initializer's parameter list out of.
        let body: String

        /// Stored properties with a default that a caller can therefore pass.
        var storedPropertiesWithDefaults: [(name: String, line: String)] {
            lines.compactMap { line in
                guard let name = storedPropertyWithDefault(in: line),
                    !isPrivate(line)
                else { return nil }

                return (name, line)
            }
        }

        /// The private ones - configuration that a modifier must reach.
        ///
        /// A property wrapper is not configuration: `@State` is what the view
        /// REMEMBERS, `@Environment` what it was handed, and neither is a
        /// caller's to set. Neither is a `let` - a constant the view is built
        /// out of, which a modifier could not change if it wanted to. What is
        /// left is a plain stored `var` with a default, which is exactly what a
        /// modifier exists to change.
        var privateConfiguration: [String] {
            lines.compactMap { line in
                let text = line.trimmingCharacters(in: .whitespaces)

                guard !text.hasPrefix("@"),
                    text.contains("var "),
                    let name = storedPropertyWithDefault(in: line),
                    isPrivate(line)
                else { return nil }

                return name
            }
        }

        /// Every parameter of an explicit initializer that carries a default.
        var defaultedInitParameters: [String] {
            var found: [String] = []

            for list in parameterLists(of: "init", in: body) {
                for parameter in parameters(in: list) where parameter.contains("=") {
                    let named = parameter.components(separatedBy: ":")[0]
                    found.append(named.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            }

            return found
        }

        /// The functions that give back another of this view - what a modifier
        /// is here.
        var modifierNames: [String] {
            lines.compactMap { line in
                guard line.contains("-> Self"),
                    let name = line.range(of: #"func\s+([a-zA-Z_][a-zA-Z0-9_]*)"#, options: .regularExpression)
                else { return nil }

                return String(line[name].split(separator: " ").last ?? "")
            }
        }
    }

    /// Every composed view in the repository: the library's `View`s with a
    /// `body` and every view an application declares.
    ///
    /// An application's views are taken whatever they conform to - a `View`,
    /// an `Element` or an `ElementView` - and the rule is the same for each.
    /// The LIBRARY's `ElementView`s are its controls, which the control recipe
    /// and ControlTests already hold to their own shape.
    private func composedViews() throws -> [ComposedView] {
        let repository = SourceTree.repository
        var found: [ComposedView] = []

        let roots = [
            ("lib/StateUI/Core/Sources", ["View"]),
            ("apps", ["View", "Element", "ElementView"]),
        ]

        // Protocols that REFINE View carry the rule with them -
        // `ExampleContent` is what every gallery example is written against. An
        // `ElementView` and the tiers refining it are elements, never composed.
        var composed = Set(["View"])
        var elements = Set(["ElementView"])
        var files: [(path: String, source: String)] = []

        for (root, _) in roots {
            for file in try swiftFiles(under: repository.appendingPathComponent(root)) {
                let path = file.path.replacingOccurrences(of: repository.path + "/", with: "")
                files.append((path, sourceWithoutLiterals(try String(contentsOf: file, encoding: .utf8))))
            }
        }

        var grew = true
        while grew {
            grew = false

            for file in files {
                for declaration in declarations(in: file.source, kinds: ["protocol"]) {
                    if !elements.contains(declaration.name),
                        !elements.isDisjoint(with: declaration.conformances)
                    {
                        elements.insert(declaration.name)
                        grew = true
                    } else if !composed.contains(declaration.name), !elements.contains(declaration.name),
                        !composed.isDisjoint(with: declaration.conformances)
                    {
                        composed.insert(declaration.name)
                        grew = true
                    }
                }
            }
        }

        // A type may be made a view by an EXTENSION rather than by its own
        // declaration - `extension Card: View {}` - and one written that
        // way would otherwise never be looked at, so its name is collected here
        // and matched below whatever the declaration says.
        //
        // PER ROOT, using that root's own set: the library counts `View`
        // alone, and taking `Element` there too made `Node` - which conforms by
        // extension and is the patch's data structure rather than a view - a
        // composed view with four defaulted initializer parameters.
        var extended: [String: Set<String>] = [:]

        for (root, kinds) in roots {
            let wanted = Set(kinds).union(composed)
            var names: Set<String> = []

            for file in files where file.path.hasPrefix(root + "/") {
                for declaration in declarations(in: file.source, kinds: ["extension"])
                where !wanted.isDisjoint(with: declaration.conformances) {
                    names.insert(declaration.name)
                }
            }

            extended[root] = names
        }

        for file in files {
            guard let root = roots.first(where: { file.path.hasPrefix($0.0 + "/") }) else { continue }

            let wanted = Set(root.1).union(composed)
            let extended = extended[root.0] ?? []

            for declaration in declarations(in: file.source, kinds: ["struct", "class", "final class"])
            where !wanted.isDisjoint(with: declaration.conformances)
                || extended.contains(declaration.name) {
                found.append(
                    ComposedView(
                        name: declaration.name,
                        file: file.path,
                        lines: ownLines(of: declaration.body),
                        body: declaration.body))
            }
        }

        return found
    }

    /// Every `.swift` file under a directory, build output never entered: an
    /// app's `.build` holds checkouts that are not this repository's code.
    private func swiftFiles(under directory: URL) throws -> [URL] {
        try SourceTree.files(under: directory, entering: SourceTree.entersSources)
            .filter { $0.hasSuffix(".swift") && !$0.hasSuffix("Package.swift") }
            .map { directory.appendingPathComponent($0) }
    }

    /// The source with every multi-line string literal taken out.
    ///
    /// The Gallery's `Listings.swift` holds every listing cut from the samples'
    /// `// listing:` regions as a multi-line literal - whole `struct … : View`
    /// declarations among them - and a scanner that reads those reads each
    /// view a second time, as an example rather than the program.
    private func sourceWithoutLiterals(_ source: String) -> String {
        var kept: [String] = []
        var inside = false

        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let markers = line.components(separatedBy: "\"\"\"").count - 1

            if markers % 2 == 1 {
                inside.toggle()
                kept.append("")
                continue
            }

            kept.append(inside ? "" : String(line))
        }

        return kept.joined(separator: "\n")
    }

    /// The scan reads a declaration's body alike whatever text stands before it: a comment of emoji and one of
    /// plain letters.
    func testTheScanReadsABodyAlikeAfterAnyText() {
        let view = "struct Card: View {\n    var body: some View { Text(\"card\") }\n}\n"
        let bodies = ["// a card\n", "// 👩‍👩‍👧 a card ✍🏽\n"].map { comment in
            declarations(in: comment + view, kinds: ["struct"]).map(\.body)
        }

        XCTAssertEqual(bodies[0], ["\n    var body: some View { Text(\"card\") }\n"])
        XCTAssertEqual(bodies[1], bodies[0])
    }

    /// A declaration is read after any run of blank lines, and the run costs the scan its length, not its square:
    /// the Gallery's listings are one of twenty thousand blank lines once their literals are taken out.
    func testARunOfBlankLinesIsReadOnce() {
        let source = String(repeating: "\n", count: 20_000) + "let card = 1\n\n  \n    struct Card: View {\n}\n"

        let started = ContinuousClock.now
        let found = declarations(in: source, kinds: ["struct"]).map(\.name)
        let read = ContinuousClock.now - started

        XCTAssertEqual(found, ["Card"])
        XCTAssertLessThan(read, .seconds(2), "read in \(read)")
    }

    /// One declaration read out of a source file.
    private struct Declaration {
        let name: String
        let conformances: Set<String>
        let body: String
    }

    /// Every declaration of the kinds asked for, with what it conforms to and
    /// the text between its braces.
    private func declarations(in source: String, kinds: [String]) -> [Declaration] {
        var found: [Declaration] = []

        // The conformance list is OPTIONAL: a type may be made a view by an
        // extension elsewhere, and one that names nothing here still has to be
        // read. The caller decides what to do with an empty list.
        // Before the head stands the space of its own line alone: space taken across lines is tried again from
        // every line of a blank run.
        let pattern =
            #"(?m)^[ \t]*(?:public |internal |private |fileprivate )?(?:final )?"#
            + #"(struct|class|protocol|extension)\s+([A-Za-z_][A-Za-z0-9_]*)\s*"#
            + #"(?:<[^>]*>)?\s*(?::\s*([^{]+))?\{"#

        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        let text = source as NSString

        for match in regex.matches(in: source, range: NSRange(location: 0, length: text.length)) {
            let kind = text.substring(with: match.range(at: 1))

            guard kinds.contains(where: { $0.hasSuffix(kind) }) else { continue }

            let name = text.substring(with: match.range(at: 2))
            let inherited =
                match.range(at: 3).location == NSNotFound
                ? "" : text.substring(with: match.range(at: 3))

            // The `where` of a generic declaration is not a conformance list.
            let listed = inherited.components(separatedBy: " where ")[0]
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .map { $0.components(separatedBy: "<")[0] }

            guard let body = bracedBody(in: source, openingAt: match.range.location + match.range.length - 1)
            else { continue }

            found.append(Declaration(name: name, conformances: Set(listed), body: body))
        }

        return found
    }

    /// The text between a brace and the one that closes it, `offset` counted in UTF-16 units as a match's range
    /// is.
    private func bracedBody(in source: String, openingAt offset: Int) -> String? {
        let units = Array(source.utf16)
        let (opening, closing) = (UInt16(UInt8(ascii: "{")), UInt16(UInt8(ascii: "}")))

        guard offset < units.count, units[offset] == opening else { return nil }

        var depth = 0
        var index = offset

        while index < units.count {
            if units[index] == opening { depth += 1 }
            if units[index] == closing {
                depth -= 1

                if depth == 0 {
                    return String(decoding: units[(offset + 1)..<index], as: UTF16.self)
                }
            }

            index += 1
        }

        return nil
    }

    /// The lines written directly in a type - nested declarations and function
    /// bodies are deeper and belong to something else.
    private func ownLines(of body: String) -> [String] {
        var kept: [String] = []
        var depth = 0

        for line in body.split(separator: "\n", omittingEmptySubsequences: false) {
            let text = String(line)

            if depth == 0 { kept.append(text) }

            depth += text.filter { $0 == "{" }.count
            depth -= text.filter { $0 == "}" }.count
            depth = max(0, depth)
        }

        return kept
    }

}

/// Whether a declaration is private - `fileprivate` counts, being just as
/// unreachable from the file that builds the view.
private func isPrivate(_ line: String) -> Bool {
    line.contains("private ")
}

/// The name of the stored property a line declares with a default value, if it
/// declares one at all.
///
/// A computed property is not one - it has a brace rather than a value - and
/// neither is anything `static`, which belongs to the type rather than to an
/// instance a caller builds.
private func storedPropertyWithDefault(in line: String) -> String? {
    let text = line.trimmingCharacters(in: .whitespaces)

    guard !text.hasPrefix("//"), !text.contains("static ") else { return nil }

    // The `=` is the whole test, and it must come before any brace: a computed
    // property has a brace and no `=`, while a defaulted CLOSURE property has
    // both, in that order - `var handler: () -> Void = { }` is a default like
    // any other, so a line with a brace must not be rejected outright. Nothing
    // after the `=` is required either: a value written on the NEXT line is
    // still a default.
    let pattern = #"^(?:@\w+(?:\([^)]*\))?\s+)*(?:public |internal |private |fileprivate )?"#
        + #"(?:var|let)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?::[^={]+)?="#

    guard let regex = try? NSRegularExpression(pattern: pattern),
        let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    else { return nil }

    return (text as NSString).substring(with: match.range(at: 1))
}

/// Every parameter list of a function of this name, as written.
private func parameterLists(of name: String, in body: String) -> [String] {
    let characters = Array(body)
    var found: [String] = []
    var index = body.startIndex

    while let range = body.range(of: name + "(", range: index..<body.endIndex) {
        index = range.upperBound

        var offset = body.distance(from: body.startIndex, to: range.upperBound) - 1
        var depth = 0
        let start = offset + 1

        while offset < characters.count {
            if characters[offset] == "(" { depth += 1 }
            if characters[offset] == ")" {
                depth -= 1

                if depth == 0 {
                    found.append(String(characters[start..<offset]))
                    break
                }
            }

            offset += 1
        }
    }

    return found
}

/// A parameter list cut at the commas that separate its parameters, rather
/// than at those inside a generic argument or a closure type.
private func parameters(in list: String) -> [String] {
    var parts: [String] = []
    var current = ""
    var depth = 0

    for character in list {
        if "([<".contains(character) { depth += 1 }
        if ")]>".contains(character) { depth -= 1 }

        if character == ",", depth == 0 {
            parts.append(current)
            current = ""
        } else {
            current.append(character)
        }
    }

    parts.append(current)
    return parts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
}
