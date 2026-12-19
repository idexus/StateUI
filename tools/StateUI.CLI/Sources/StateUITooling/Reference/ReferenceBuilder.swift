// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// Joins the compiler's comments to the exact public signatures kept by the checkout.
/// Design: docs/design/tooling/explain.md#records
struct ReferenceBuilder {
    let root: URL

    private struct Comment {
        let declaration: String
        let text: String
        let path: String?
        let line: Int?
    }

    private func comments(in graphs: URL) throws -> [String: [Comment]] {
        var index: [String: [Comment]] = [:]
        for file in try FileManager.default.contentsOfDirectory(atPath: graphs.path).sorted() where file.hasSuffix(".symbols.json") {
            let data = try Data(contentsOf: graphs.appendingPathComponent(file))
            let graph = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            for symbol in graph?["symbols"] as? [[String: Any]] ?? [] {
                guard let path = symbol["pathComponents"] as? [String],
                      let fragments = symbol["declarationFragments"] as? [[String: Any]] else { continue }
                let comment = symbol["docComment"] as? [String: Any]
                let text = (comment?["lines"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined(separator: "\n")
                let declaration = fragments.compactMap { $0["spelling"] as? String }.joined()
                    .split(whereSeparator: \.isWhitespace).joined(separator: " ")
                let location = symbol["location"] as? [String: Any]
                let line = (location?["position"] as? [String: Int])?["line"].map { $0 + 1 }
                let source = (location?["uri"] as? String).flatMap(URL.init(string:))?.path
                let relative = source.flatMap { name -> String? in
                    guard let place = name.range(of: "/lib/StateUI/") else { return nil }
                    return String(name[name.index(after: place.lowerBound)...])
                }
                let module = file.hasPrefix("StateUITesting.") ? "StateUITesting" : "StateUI"
                index[module + "." + path.joined(separator: "."), default: []].append(
                    Comment(declaration: declaration, text: text, path: relative, line: line))
            }
        }
        return index
    }

    func symbols(graphs: URL) throws -> [ReferenceIndex.Symbol] {
        let index = try comments(in: graphs)
        guard !index.isEmpty else { throw ReferenceIndex.issue("NO_GRAPH", "The compiler produced no symbols.") }
        var result: [ReferenceIndex.Symbol] = []
        for module in ["StateUI", "StateUI.extending", "StateUITesting"] {
            let file = root.appendingPathComponent("lib/StateUI/exports/api/\(module).txt")
            let api = try String(contentsOf: file, encoding: .utf8)
            for raw in api.split(separator: "\n") {
                guard let split = raw.firstIndex(of: " "), let end = raw.range(of: ": ") else {
                    throw ReferenceIndex.issue("INVALID_API", "Invalid API record in \(file.lastPathComponent).")
                }
                let kind = String(raw[..<split])
                let name = String(raw[raw.index(after: split)..<end.lowerBound])
                let signature = String(raw[end.upperBound...])
                let owner = module == "StateUITesting" ? module : "StateUI"
                let options = kind == "swift.conformance" ? [] : index[owner + "." + name] ?? []
                let matches = options.filter { signature == $0.declaration || signature.hasPrefix($0.declaration + " in extension where ") }
                let match = matches.count == 1 ? matches.first : (options.count == 1 ? options.first : nil)
                result.append(.init(module: module, kind: kind, name: name, signature: signature,
                                    documentation: match?.text.isEmpty == false ? match?.text : nil,
                                    source: match?.path, line: match?.line))
            }
        }
        return result
    }

    private func files(_ directory: String, suffix: String) -> [String] {
        let base = root.appendingPathComponent(directory)
        let entries = FileManager.default.enumerator(atPath: base.path)?.allObjects as? [String] ?? []
        return entries.filter { $0.hasSuffix(suffix) }.map { directory + "/" + $0.replacingOccurrences(of: "\\", with: "/") }.sorted()
    }

    private func read(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func evidence(examples: [[String: String]]) throws -> ReferenceIndex.Evidence {
        var proof = ReferenceIndex.Evidence()
        for row in examples {
            guard let source = row["source"], let compiled = row["compiled"],
                  let line = row["line"].flatMap(Int.init), let document = row["document"], let calls = row["calls"] else {
                throw ReferenceIndex.issue("INVALID_EXAMPLE", "The compiler evidence is incomplete.")
            }
            let example = ReferenceIndex.Example(document: document, line: line, source: source, compiled: compiled)
            for name in calls.split(separator: "\n").map(String.init) {
                if let old = proof.exampleFor[name], let previous = proof.examples[old],
                   previous.source.utf8.count <= source.utf8.count { continue }
                let id = document + "#" + String(line)
                proof.exampleFor[name] = id
                proof.examples[id] = example
            }
        }
        let chosen = Set(proof.exampleFor.values)
        proof.examples = proof.examples.filter { chosen.contains($0.key) }
        for path in files("lib/StateUI/exports/marks", suffix: ".txt") {
            let host = URL(fileURLWithPath: path).deletingLastPathComponent().lastPathComponent
            for line in try read(path).split(separator: "\n") where !line.hasPrefix("#") {
                guard let split = line.range(of: ": ") else { continue }
                let key = String(line[..<split.lowerBound])
                proof.marks[key, default: [:]][host] = String(line[split.upperBound...])
            }
        }
        for path in files("docs/controls", suffix: ".md") where !path.contains("/tiers/") {
            let receiver = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            for (offset, line) in try read(path).components(separatedBy: "\n").enumerated() where line.contains("<tbody><tr></tr><tr><td") {
                let cells = line.components(separatedBy: "</td>")
                guard cells.count >= 5 else { continue }
                let names = cells[0].components(separatedBy: "<code>").dropFirst().compactMap { part in
                    part.components(separatedBy: "</code>").first
                }
                guard let external = names.first, let member = names.last else { continue }
                let key = receiver + "." + member
                let kind = cells[1].replacingOccurrences(of: "<td>", with: "")
                let layer = cells[3].replacingOccurrences(of: "<td>", with: "")
                proof.contracts[receiver + "." + external] = .init(
                    key: key, kind: kind, layer: layer, document: path, line: offset + 1)
            }
        }
        for path in files("apps/Gallery/Sources/Samples", suffix: ".swift") {
            let content = try read(path)
            guard let start = content.range(of: "static let id = \"") else { continue }
            let id = String(content[start.upperBound...].prefix { $0 != "\"" && $0 != "\n" })
            guard !id.isEmpty else { continue }
            var called: [String: Set<String>] = [:]
            for name in proof.contracts.keys {
                let components = name.components(separatedBy: ".")
                guard components.count == 2 else { continue }
                let members = called[components[0]] ?? Self.members(calledOn: components[0], in: content)
                called[components[0]] = members
                guard members.contains(components[1]) else { continue }
                proof.gallery[name, default: []].append(id)
            }
        }
        for path in files("docs/authoring", suffix: ".md") {
            let lines = try read(path).components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.hasPrefix("<!-- stateui-unavailable ") {
                let key = String(line.dropFirst("<!-- stateui-unavailable ".count).dropLast(4))
                guard let reason = lines.dropFirst(index + 1).first(where: { !$0.isEmpty }), !key.isEmpty else {
                    throw ReferenceIndex.issue("INVALID_CONTEXT", "Missing context description in \(path).")
                }
                proof.unavailable[key] = reason
            }
            guard let names = lines.first(where: { $0.hasPrefix("<!-- stateui-explain ") }) else { continue }
            guard let run = lines.first(where: { $0.hasPrefix("stateui repo test --suite ") }),
                  let file = lines.compactMap({ line -> String? in
                      guard let start = line.range(of: "](../../lib/StateUI/StateUI.Testing/Tests/Recipes/"),
                            line.contains("Tests.swift") else { return nil }
                      return "lib/StateUI/StateUI.Testing/Tests/Recipes/" + line[start.upperBound...].prefix { $0 != ")" }
                  }).first, files("lib/StateUI/StateUI.Testing/Tests/Recipes", suffix: ".swift").contains(file) else {
                throw ReferenceIndex.issue("INVALID_RECIPE", "Missing test or run command in \(path).")
            }
            for name in names.dropFirst("<!-- stateui-explain ".count).dropLast(4).split(separator: " ") {
                let test = try read(file).components(separatedBy: "\n").drop(while: { !$0.contains("import StateUI") })
                proof.recipes[String(name)] = .init(guide: path, code: test.joined(separator: "\n"), test: file, run: run)
            }
        }
        return proof
    }
}

extension ReferenceBuilder {
    /// The members called on `receiver` in `source`: each `.name` on a chain beginning `Receiver(` - its modifiers,
    /// past its arguments and trailing closures - never a word standing elsewhere in the file.
    /// Design: docs/design/tooling/explain.md#records
    static func members(calledOn receiver: String, in source: String) -> Set<String> {
        let characters = code(of: source)
        let name = Array(receiver + "(")
        func identifier(_ character: Character) -> Bool { character.isLetter || character.isNumber || character == "_" }
        /// The index past the group opening at `start`, its strings and nested groups passed over.
        func pastGroup(_ start: Int) -> Int {
            var (index, depth, quoted, escaped) = (start, 0, false, false)
            while index < characters.count {
                let character = characters[index]
                index += 1
                if quoted {
                    if escaped { escaped = false } else if character == "\\" { escaped = true } else if character == "\"" { quoted = false }
                } else if character == "\"" {
                    quoted = true
                } else if "([{".contains(character) {
                    depth += 1
                } else if ")]}".contains(character) {
                    depth -= 1
                    if depth == 0 { return index }
                }
            }
            return index
        }
        /// The index of the next character that is no space and no comment from `start`.
        func skipped(_ start: Int) -> Int {
            var index = start
            while index < characters.count {
                if characters[index].isWhitespace { index += 1; continue }
                if characters[index] == "/", index + 1 < characters.count, characters[index + 1] == "/" {
                    while index < characters.count, characters[index] != "\n" { index += 1 }
                    continue
                }
                break
            }
            return index
        }
        var found = Set<String>()
        var start = 0
        while start + name.count <= characters.count {
            defer { start += 1 }
            guard Array(characters[start..<start + name.count]) == name, start == 0 || !identifier(characters[start - 1]) else { continue }
            var index = pastGroup(start + receiver.count)
            while true {
                index = skipped(index)
                guard index < characters.count else { break }
                if characters[index] == "{" { index = pastGroup(index); continue }
                guard characters[index] == ".", index + 1 < characters.count, identifier(characters[index + 1]) else { break }
                var end = index + 1
                while end < characters.count, identifier(characters[end]) { end += 1 }
                found.insert(String(characters[index + 1..<end]))
                index = end < characters.count && characters[end] == "(" ? pastGroup(end) : end
            }
        }
        return found
    }

    /// `source` with its comments and the text of its string and regex literals - raw ones too - blanked, every
    /// character in its place; what an interpolation holds stays, as it is code, and the end of a literal or an
    /// interpolation stands as `;`, so no chain reads across it.
    static func code(of source: String) -> [Character] {
        var characters = Array(source)
        /// A literal's end: its quotes - one or three - or a regex's slash, and the `#`s of a raw one.
        struct Closing { let delimiter: String; let hashes: Int; let interpolates: Bool }
        enum Mode { case code, line, block(Int), text(Closing), interpolation(Int) }
        var mode = Mode.code
        var stack: [Mode] = []
        var index = 0
        func at(_ text: String, from offset: Int = 0) -> Bool {
            let wanted = Array(text)
            let start = index + offset
            return start + wanted.count <= characters.count && Array(characters[start..<(start + wanted.count)]) == wanted
        }
        func blank(_ count: Int, ending: Bool = false) {
            for offset in 0..<min(count, characters.count - index) where !characters[index + offset].isNewline {
                characters[index + offset] = ending && offset == count - 1 ? ";" : " "
            }
            index += count
        }
        /// Where an expression may begin: a bare `/` there opens a regex, elsewhere it divides.
        func expressionStarts() -> Bool {
            var before = index - 1
            while before >= 0, characters[before].isWhitespace { before -= 1 }
            return before < 0 || "(,=:[{;!&|?".contains(characters[before])
        }
        func opening() -> Closing? {
            var hashes = 0
            while index + hashes < characters.count, characters[index + hashes] == "#" { hashes += 1 }
            if at("\"\"\"", from: hashes) { return Closing(delimiter: "\"\"\"", hashes: hashes, interpolates: true) }
            if at("\"", from: hashes) { return Closing(delimiter: "\"", hashes: hashes, interpolates: true) }
            if at("/", from: hashes), !at("//", from: hashes), !at("/*", from: hashes), hashes > 0 || expressionStarts(),
               !(hashes == 0 && index + 1 < characters.count && characters[index + 1].isWhitespace) {
                return Closing(delimiter: "/", hashes: hashes, interpolates: false)
            }
            return nil
        }
        while index < characters.count {
            switch mode {
            case .code, .interpolation:
                if case .interpolation(let depth) = mode {
                    if characters[index] == "(" { mode = .interpolation(depth + 1) }
                    if characters[index] == ")" {
                        if depth == 0 { mode = stack.popLast() ?? .code; blank(1, ending: true); continue }
                        mode = .interpolation(depth - 1)
                    }
                }
                if at("//") { stack.append(mode); mode = .line; blank(2) }
                else if at("/*") { stack.append(mode); mode = .block(1); blank(2) }
                else if let closing = opening() {
                    stack.append(mode)
                    mode = .text(closing)
                    blank(closing.hashes + closing.delimiter.count)
                } else { index += 1 }
            case .line:
                if characters[index].isNewline { mode = stack.popLast() ?? .code; index += 1 } else { blank(1) }
            case .block(let depth):
                if at("*/") {
                    blank(2)
                    mode = depth == 1 ? stack.popLast() ?? .code : .block(depth - 1)
                } else if at("/*") { mode = .block(depth + 1); blank(2) } else { blank(1) }
            case .text(let closing):
                let escape = "\\" + String(repeating: "#", count: closing.hashes)
                let end = closing.delimiter + String(repeating: "#", count: closing.hashes)
                if closing.interpolates, at(escape + "(") { stack.append(mode); mode = .interpolation(0); blank(escape.count + 1) }
                else if at(escape) { blank(escape.count + 1) }
                else if at(end) { blank(end.count, ending: true); mode = stack.popLast() ?? .code }
                else { blank(1) }
            }
        }
        return characters
    }
}
