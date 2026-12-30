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
                let module = ["StateUIFoundation", "StateUITesting"].first { file.hasPrefix($0 + ".") } ?? "StateUI"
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
        for module in ["StateUI", "StateUI.extending", "StateUIFoundation", "StateUITesting"] {
            let file = root.appendingPathComponent("lib/StateUI/exports/api/\(module).txt")
            let api = try String(contentsOf: file, encoding: .utf8)
            for raw in api.split(separator: "\n") {
                guard let split = raw.firstIndex(of: " "), let end = raw.range(of: ": ") else {
                    throw ReferenceIndex.issue("INVALID_API", "Invalid API record in \(file.lastPathComponent).")
                }
                let kind = String(raw[..<split])
                let name = String(raw[raw.index(after: split)..<end.lowerBound])
                let signature = String(raw[end.upperBound...])
                let owner = module == "StateUI.extending" ? "StateUI" : module
                let member = ReferenceIndex.Symbol.spelling(name)
                let options = kind == "swift.conformance" ? [] : index[owner + "." + member] ?? []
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

    func evidence(
        examples: [[String: String]], declarations: [ReferenceIndex.Symbol]
    ) throws -> ReferenceIndex.Evidence {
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
        var rows: [String: [ContractRow]] = [:]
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
                let contract = ReferenceIndex.Contract(key: key, kind: kind, layer: layer, document: path, line: offset + 1)
                let payload = cells[2].replacingOccurrences(of: "<td><code>", with: "")
                    .replacingOccurrences(of: "</code>", with: "")
                rows[receiver + "." + external, default: []].append(ContractRow(contract: contract, payload: payload))
            }
        }
        proof.contracts = try Self.index(rows, declarations: declarations)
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
        let recipes = try RecipePackages(in: root)
        let command = "stateui repo test --suite "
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
            guard let run = lines.first(where: { $0.hasPrefix(command) }),
                  let suite = run.dropFirst(command.count).split(separator: " ").first,
                  let tests = recipes.tests(for: String(suite)),
                  let file = lines.compactMap({ line -> String? in
                      guard let start = line.range(of: "](../../\(tests)/") else { return nil }
                      let name = line[start.upperBound...].prefix { $0 != ")" }
                      return name.hasSuffix("Tests.swift") ? tests + "/" + name : nil
                  }).first, files(tests, suffix: ".swift").contains(file) else {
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
        let tokens = tokens(in: source)
        func pastGroup(_ start: Int) -> Int {
            var depth = 0
            for index in start..<tokens.count {
                switch tokens[index] {
                case "(", "[", "{": depth += 1
                case ")", "]", "}":
                    depth -= 1
                    if depth == 0 { return index + 1 }
                default: break
                }
            }
            return tokens.count
        }

        var found = Set<String>()
        for start in tokens.indices where tokens[start] == receiver && start + 1 < tokens.count && tokens[start + 1] == "(" {
            var index = pastGroup(start + 1)
            while index < tokens.count {
                if tokens[index] == "{" { index = pastGroup(index); continue }
                guard tokens[index] == ".", index + 1 < tokens.count,
                      let first = tokens[index + 1].first, first.isLetter || first == "_" else { break }
                found.insert(tokens[index + 1])
                index += 2
                if index < tokens.count, tokens[index] == "(" { index = pastGroup(index) }
            }
        }
        return found
    }

    /// Literal boundaries separate chains. An interpolation contains ordinary Swift tokens.
    private static func tokens(in source: String) -> [String] {
        let characters = Array(source)
        var tokens: [String] = []
        struct Closing { let delimiter: String; let hashes: Int; let interpolates: Bool }
        enum Mode { case code, line, block(Int), text(Closing), interpolation(Int) }
        var mode = Mode.code
        var stack: [Mode] = []
        var index = 0
        func at(_ text: String, from offset: Int = 0) -> Bool {
            characters.dropFirst(index + offset).starts(with: text)
        }
        func skip(_ count: Int, ending: Bool = false) {
            if ending { tokens.append(";") }
            index += count
        }
        func identifier(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "_" || c == "$" }
        func bareRegexEnd() -> Int? {
            guard index + 1 < characters.count, !characters[index + 1].isWhitespace else { return nil }
            if let last = tokens.last {
                let keywords = ["return", "throw", "case", "yield", "try", "await", "in", "where", "if", "guard", "while"]
                guard keywords.contains(last) || "([{:;,=!?&|+-*%<>~^".contains(last) else { return nil }
            }
            var cursor = index + 1
            var depth = 0
            var trailingSpace = false
            while cursor < characters.count, !characters[cursor].isNewline {
                let character = characters[cursor]
                switch character {
                case "\\":
                    cursor += 1
                    guard cursor < characters.count, !characters[cursor].isNewline else { return nil }
                case "(": depth += 1
                case ")":
                    guard depth > 0 else { return nil }
                    depth -= 1
                case "/": return trailingSpace ? nil : cursor + 1
                default: break
                }
                trailingSpace = character.isWhitespace
                cursor += 1
            }
            return nil
        }
        func opening() -> Closing? {
            var hashes = 0
            while index + hashes < characters.count, characters[index + hashes] == "#" { hashes += 1 }
            if at("\"\"\"", from: hashes) { return Closing(delimiter: "\"\"\"", hashes: hashes, interpolates: true) }
            if at("\"", from: hashes) { return Closing(delimiter: "\"", hashes: hashes, interpolates: true) }
            if hashes > 0, at("/", from: hashes) { return Closing(delimiter: "/", hashes: hashes, interpolates: false) }
            return nil
        }
        while index < characters.count {
            switch mode {
            case .code, .interpolation:
                if case .interpolation(let depth) = mode {
                    if characters[index] == "(" { mode = .interpolation(depth + 1) }
                    if characters[index] == ")" {
                        if depth == 0 { mode = stack.popLast() ?? .code; skip(1, ending: true); continue }
                        mode = .interpolation(depth - 1)
                    }
                }
                if at("//") { stack.append(mode); mode = .line; skip(2) }
                else if at("/*") { stack.append(mode); mode = .block(1); skip(2) }
                else if characters[index] == "/", let end = bareRegexEnd() { skip(end - index, ending: true) }
                else if let closing = opening() {
                    stack.append(mode)
                    mode = .text(closing)
                    skip(closing.hashes + closing.delimiter.count)
                } else if identifier(characters[index]) {
                    let start = index
                    repeat { index += 1 } while index < characters.count && identifier(characters[index])
                    tokens.append(String(characters[start..<index]))
                } else {
                    if !characters[index].isWhitespace { tokens.append(String(characters[index])) }
                    index += 1
                }
            case .line:
                if characters[index].isNewline { mode = stack.popLast() ?? .code; index += 1 } else { skip(1) }
            case .block(let depth):
                if at("*/") {
                    skip(2)
                    mode = depth == 1 ? stack.popLast() ?? .code : .block(depth - 1)
                } else if at("/*") { mode = .block(depth + 1); skip(2) } else { skip(1) }
            case .text(let closing):
                let escape = "\\" + String(repeating: "#", count: closing.hashes)
                let end = closing.delimiter + String(repeating: "#", count: closing.hashes)
                if closing.interpolates, at(escape + "(") { stack.append(mode); mode = .interpolation(0); skip(escape.count + 1, ending: true) }
                else if at(escape) { skip(escape.count + 1) }
                else if at(end) { skip(end.count, ending: true); mode = stack.popLast() ?? .code }
                else { skip(1) }
            }
        }
        return tokens
    }
}
