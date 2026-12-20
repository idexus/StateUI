// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Direct XCTestCase declarations, their extensions and the runner's literal list.
/// Design: docs/design/tooling/repository.md#the-android-hosts-suite
struct AndroidTestRegistry {
    private typealias Token = SwiftSourceTokens.Token
    private var classes: [TestName] = []
    private var methods: [(owner: TestName, name: TestName)] = []
    private var listed: [TestName: Set<TestName>] = [:]
    private var registered = Set<TestName>()

    mutating func read(_ source: String, runner: Bool = false) {
        let tokens = SwiftSourceTokens.read(source)
        if runner { readRunner(tokens) }
        for i in tokens.indices {
            guard i + 2 < tokens.count, let keyword = tokens[i].word, keyword == "class" || keyword == "extension",
                  let owner = tokens[i + 1].identifier else { continue }
            let declaration = tokens[(i + 2)...]
            if keyword == "class" {
                guard declaration.count >= 3, tokens[i + 2].word == ":", tokens[i + 3].word == "XCTestCase" else { continue }
                classes.append(owner)
            }
            guard let body = declaration.first(where: { $0.contents("{") != nil })?.contents("{") else { continue }
            readMembers(body, owner: owner)
        }
    }

    var missing: [String] {
        let cases = Set(classes)
        let tests = methods.filter { cases.contains($0.owner) && listed[$0.owner]?.contains($0.name) != true }
        return tests.map { $0.name.text } + classes.filter { !registered.contains($0) }.map(\.text)
    }

    private mutating func readMembers(_ body: [Token], owner: TestName) {
        for i in body.indices where i + 2 < body.count {
            if body[i].word == "func", let name = body[i + 1].identifier,
               name.text.utf8.starts(with: "test".utf8), body[i + 2].contents("(")?.isEmpty == true {
                methods.append((owner, name))
            }
            guard body[i].word == "static", body[i + 1].word == "let" || body[i + 1].word == "var",
                  body[i + 2].word == "allTests", let list = Self.array(after: body[(i + 3)...]) else { continue }
            for entry in list {
                guard let pair = entry.contents("("), pair.count == 3, case .literal(let label) = pair[0],
                      pair[1].word == ",", let name = pair[2].identifier, TestName(label) == name else { continue }
                listed[owner, default: []].insert(name)
            }
        }
    }

    private static func array(after declaration: ArraySlice<Token>) -> [Token]? {
        for i in declaration.indices {
            if declaration[i].word == "=" { return declaration[(i + 1)...].first?.contents("[") }
            if let getter = declaration[i].contents("{") {
                return getter.drop(while: { $0.word == "return" }).first?.contents("[")
            }
        }
        return nil
    }

    private mutating func readRunner(_ tokens: [Token]) {
        let list: [Token]
        if let i = tokens.indices.first(where: { i in
            i > 0 && tokens[i].word == "testCases" && (tokens[i - 1].word == "let" || tokens[i - 1].word == "var")
        }) {
            list = Self.array(after: tokens[(i + 1)...]) ?? []
        } else {
            list = tokens
        }
        for i in list.indices where list[i].word == "testCase" && i + 1 < list.count {
            guard let call = list[i + 1].contents("("), call.count == 3, let type = call[0].identifier,
                  call[1].word == ".", call[2].word == "allTests" else { continue }
            registered.insert(type)
        }
    }
}

private extension SwiftSourceTokens.Token {
    var identifier: TestName? {
        guard let word, SwiftIdentifier.accepts(word[...].unicodeScalars) else { return nil }
        return TestName(word)
    }
}
