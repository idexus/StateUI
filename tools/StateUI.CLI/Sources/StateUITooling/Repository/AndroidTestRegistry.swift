// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIToolingProtocol

/// Direct XCTestCase declarations, their extensions and the runner's literal list.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
struct AndroidTestRegistry {
    private typealias Token = SwiftSourceTokens.Token
    private var classes: [TestName] = []
    private var methods: [(owner: TestName, name: TestName)] = []
    private var lists: [TestName: (path: String, declaration: ArraySlice<Token>)] = [:]
    private var registered = Set<TestName>()

    mutating func read(_ source: String, runner: Bool = false, path: String = "") throws {
        let tokens = try SwiftSourceTokens.read(source)
        guard !tokens.contains(where: { $0.word == "#if" }) else { throw Self.unsupported("conditional declarations") }
        if runner { try readRunner(tokens) }
        for i in tokens.indices {
            guard i + 2 < tokens.count, let keyword = tokens[i].word, keyword == "class" || keyword == "extension",
                  let owner = tokens[i + 1].identifier else { continue }
            let declaration = tokens[(i + 2)...]
            if keyword == "class" {
                guard declaration.first?.word == ":" else { continue }
                let base = declaration.dropFirst()
                guard base.first?.word == "XCTestCase" || base.prefix(3).compactMap(\.word) == ["XCTest", ".", "XCTestCase"] else { continue }
                classes.append(owner)
            } else if declaration.first?.word == "." {
                continue
            }
            guard let body = declaration.first(where: { $0.contents("{") != nil })?.contents("{") else { continue }
            try readMembers(body, owner: owner, path: path)
        }
    }

    var missing: [String] {
        get throws {
            let cases = Set(classes)
            var listed: [TestName: Set<TestName>] = [:]
            var missing: [String] = []
            for (owner, name) in methods where cases.contains(owner) {
                if listed[owner] == nil { listed[owner] = try registrations(of: owner) }
                if listed[owner]?.contains(name) != true { missing.append(name.text) }
            }
            return missing + classes.filter { !registered.contains($0) }.map(\.text)
        }
    }

    private mutating func readMembers(_ body: [Token], owner: TestName, path: String) throws {
        guard !body.contains(where: { $0.word == "#if" }) else { throw Self.unsupported(owner.text) }
        for i in body.indices where i + 2 < body.count {
            if body[i].word == "func", let spelling = body[i + 1].word,
               spelling.utf8.starts(with: "test".utf8), body[i + 2].contents("(")?.isEmpty == true {
                guard let name = body[i + 1].identifier else {
                    throw ToolingError(.invalidConfiguration, "Cannot read \(owner.text).\(spelling). Use an ordinary test identifier.")
                }
                methods.append((owner, name))
            }
            guard body[i].word == "let" || body[i].word == "var", body[i + 1].word == "allTests" else { continue }
            guard Self.isStatic(body[..<i]), lists[owner] == nil else { throw Self.unsupported(owner.text + ".allTests") }
            lists[owner] = (path, body[(i + 2)...])
        }
    }

    private func registrations(of owner: TestName) throws -> Set<TestName> {
        guard let (path, declaration) = lists[owner] else { return [] }
        let context = owner.text + ".allTests"
        do {
            let list = try Self.array(after: declaration, context: context)
            var names = Set<TestName>()
            for entry in list where entry.word != "," {
                guard let pair = entry.contents("("), pair.count == 3 || pair.count == 5,
                      case .literal(let label) = pair[0], pair[1].word == ",",
                      !label.contains("\\"), !label.contains("\n"), !label.contains("\r"),
                      let name = pair.last?.identifier else { throw Self.unsupported(context) }
                if pair.count == 5 {
                    guard pair[3].word == ".", let qualifier = pair[2].identifier else { throw Self.unsupported(context) }
                    guard qualifier == owner || qualifier.text == "Self" else { continue }
                }
                if TestName(label) == name { names.insert(name) }
            }
            return names
        } catch let error as ToolingError {
            throw ToolingError(error.code, "\(path): \(error.message)")
        }
    }

    private static func isStatic(_ prefix: ArraySlice<Token>) -> Bool {
        for token in prefix.reversed() {
            if token.word == "static" { return true }
            if token.contents("(") != nil { continue }
            guard let word = token.word,
                  ["private", "fileprivate", "internal", "package", "public", "open", "final", "nonisolated",
                   "isolated", "lazy", "weak", "unowned", "override"].contains(word) else { break }
        }
        return false
    }

    private static func unsupported(_ context: String) -> ToolingError {
        ToolingError(.invalidConfiguration, "Cannot read \(context). Use an unconditional literal array stored or returned directly.")
    }

    private static func array(after declaration: ArraySlice<Token>, context: String) throws -> [Token] {
        for i in declaration.indices {
            if declaration[i].word == "=" {
                let value = declaration[(i + 1)...]
                guard let array = value.first?.contents("[") else { break }
                if let next = value.dropFirst().first, next.word != ";", next.word != "@", next.identifier == nil {
                    break
                }
                return array
            }
            if var getter = declaration[i].contents("{") {
                if getter.count == 2, getter[0].word == "get", let block = getter[1].contents("{") { getter = block }
                if getter.first?.word == "return" { getter.removeFirst() }
                if getter.last?.word == ";" { getter.removeLast() }
                guard getter.count == 1, let array = getter[0].contents("[") else { break }
                return array
            }
        }
        throw unsupported(context)
    }

    private mutating func readRunner(_ tokens: [Token]) throws {
        let list: [Token]
        if let i = tokens.indices.first(where: { i in
            i > 0 && tokens[i].word == "testCases" && (tokens[i - 1].word == "let" || tokens[i - 1].word == "var")
        }) {
            list = try Self.array(after: tokens[(i + 1)...], context: "testCases")
        } else {
            list = tokens
        }
        var entries = list[...]
        while let first = entries.first {
            guard first.word == "testCase", let call = entries.dropFirst().first?.contents("("),
                  call.count == 3, let type = call[0].identifier, call[1].word == ".",
                  call[2].word == "allTests" else { throw Self.unsupported("testCases") }
            registered.insert(type)
            entries = entries.dropFirst(2)
            if entries.first?.word == "," { entries = entries.dropFirst() }
        }
    }
}

private extension SwiftSourceTokens.Token {
    var identifier: TestName? {
        guard let word, SwiftIdentifier.accepts(word[...].unicodeScalars) else { return nil }
        return TestName(word)
    }
}
