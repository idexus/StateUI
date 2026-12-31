// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// The code a page shows, read from the code that runs: each region a source marks
/// `// listing: <name>` to `// listing: end` - `// listing: <name>, <name>` for code several listings show, a
/// region inside another for a part of it one shows - a name's regions in one file joined in order, every line of
/// them shown as it is written.
enum ListingRegions {
    /// The extensions of the sources a region may stand in.
    static let extensions: Set = ["swift", "java", "kt", "js", "mjs", "c", "h", "cpp", "hpp", "metal", "glsl", "hlsl"]

    /// Every listing the Gallery's sources and hosts mark, by name, with the files each is cut from - or what is
    /// wrong with their marks. A name
    /// marked in several files joins them in the order of their paths, each part headed by the path of the file
    /// it stands in.
    static func all() throws -> (listings: [String: String], files: [String: [String]], problems: [String]) {
        var listings: [String: String] = [:]
        var files: [String: [String]] = [:]
        var problems: [String] = []
        let sources = try (GallerySources.files(under: "Sources", extensions: extensions)
            + GallerySources.files(under: "Platforms", extensions: extensions))
            .filter { !$0.path.hasSuffix("/Listings.swift") }

        for file in sources {
            let read = regions(in: file.text)
            problems += read.problems.map { "\(file.path): \($0)" }

            for (name, text) in read.regions {
                let part = "// \(file.path)\n\(text)"
                listings[name] = listings[name].map { $0 + "\n\n" + part } ?? part
                files[name, default: []].append(file.path)
            }
        }

        return (listings, files, problems)
    }

    /// The listings a sample's file shows: each example it declares, by its name, and every name its code joins
    /// or its host's half marks.
    static func names(shownBy text: String) -> (examples: [String], named: [String]) {
        let declared = try! Regex(#"(?m)^(?:private |fileprivate )?struct (\w+)\s*:[^{]*\bExampleContent\b"#)
        let examples = text.matches(of: declared).compactMap { $0.output[1].substring.map(String.init) }
        let named = text.matches(of: try! Regex(#"Listings\.joined\(([^)]*)\)|marked: ([^)]*)\)"#)).flatMap { match in
            String(text[match.range]).matches(of: try! Regex(#""([^"]+)""#))
                .compactMap { $0.output[1].substring.map(String.init) }
        }
        return (examples, named)
    }

    /// The regions `text` marks, by name, each name's joined in order with a blank line between, every line as it
    /// is written. A region may stand inside another - a handbook's cut of a sample's code - and its lines are then
    /// both listings'.
    static func regions(in text: String) -> (regions: [(String, String)], problems: [String]) {
        var regions: [(name: String, text: String)] = []
        var problems: [String] = []
        var open: [OpenRegion] = []

        for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let marker = line.trimmingCharacters(in: .whitespaces)
            if marker.hasPrefix("// listing: ") {
                let name = String(marker.dropFirst("// listing: ".count))
                guard name == "end" else {
                    let names = name.components(separatedBy: ", ")
                    if let twice = names.first(where: { name in open.contains { $0.names.contains(name) } }) {
                        problems.append("line \(number + 1) begins `\(twice)` inside itself")
                    }
                    open.append(OpenRegion(names: names))
                    continue
                }
                guard let closed = open.popLast() else {
                    problems.append("line \(number + 1) ends a region none began")
                    continue
                }
                // Each region is moved left on its own, so one cut from inside a type stands beside one
                // cut from the file's top - unless an earlier region of the name left a type open, inside
                // which it then stands.
                for name in closed.names {
                    if let at = regions.firstIndex(where: { $0.name == name }) {
                        let text = dedented(closed.lines)
                        let closing = text.prefix { $0 == "}" }.count
                        let depth = max(0, openBraces(in: regions[at].text) - closing)
                        regions[at].text += "\n\n" + indented(text, by: depth * 4)
                    } else {
                        regions.append((name, dedented(closed.lines)))
                    }
                }
                continue
            }

            for index in open.indices {
                open[index].lines.append(line)
            }
        }
        if let unended = open.last { problems.append("`\(unended.names.joined(separator: ", "))` is never ended") }

        return (regions.map { ($0.name, $0.text) }, problems)
    }

    /// A region begun and not yet ended: its names and its lines so far.
    private struct OpenRegion {
        let names: [String]
        var lines: [Substring] = []
    }

    /// How many braces `text` leaves open, its strings and comments aside.
    private static func openBraces(in text: String) -> Int {
        var open = 0
        for line in text.split(separator: "\n") {
            var quoted = false
            var previous: Character = " "
            for character in line {
                defer { previous = character }
                if character == "\"", previous != "\\" { quoted.toggle() }
                if quoted { continue }
                if character == "/", previous == "/" { break }
                if character == "{" { open += 1 }
                if character == "}" { open -= 1 }
            }
        }
        return open
    }

    /// The text moved right by `spaces`, its empty lines left empty.
    private static func indented(_ text: String, by spaces: Int) -> String {
        guard spaces > 0 else { return text }
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : String(repeating: " ", count: spaces) + $0 }
            .joined(separator: "\n")
    }

    /// The lines moved left as one, as far as the least indented allows.
    private static func dedented(_ lines: [Substring]) -> String {
        let indent = lines.filter { !$0.allSatisfy(\.isWhitespace) }.map { $0.prefix { $0 == " " }.count }.min() ?? 0
        return lines.map { $0.allSatisfy(\.isWhitespace) ? "" : String($0.dropFirst(indent)) }
            .joined(separator: "\n")
    }
}
