// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

/// What the reference links a member to: its dictionary row and the Gallery samples calling it.
final class ReferenceBuilderTests: XCTestCase {
    func testAnApplicationRecipeUsesItsOwnCheckedTestsAndTracksTheCodeTheyRun() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("reference-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        func write(_ path: String, _ text: String) throws {
            let file = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file)
        }
        try write("stateui-tests.json", """
            {"schemaVersion":1,"suites":[{"id":"desk","runner":"swiftpm","package":"apps/Desk"}],
             "checks":{"explain.recipes.desk":{"suite":"desk","selectors":["PageTests"]}}}
            """)
        let guide = "docs/authoring/desk.md"
        let test = "apps/Desk/Tests/PageTests.swift"
        let command = "stateui repo test --suite desk --filter PageTests"
        let page = "<!-- stateui-explain Field -->\n[the test](../../\(test))\n\(command)"
        try write(guide, page)
        try write(test, "import StateUI\nclass PageTests {}")
        let builder = ReferenceBuilder(root: root)
        let initial = try ReferenceIndex.fingerprint(root)
        try write("apps/Desk/Sources/Page.swift", "import StateUI")
        let edited = try ReferenceIndex.fingerprint(root)
        XCTAssertNotEqual(initial, edited)
        try write(test, "import StateUI\nclass PageTests { func testTyping() {} }")
        XCTAssertNotEqual(edited, try ReferenceIndex.fingerprint(root))
        let recipe = try XCTUnwrap(builder.evidence(examples: [], declarations: []).recipes["Field"])
        XCTAssertEqual(recipe.test, test)
        XCTAssertEqual(recipe.run, command)
        XCTAssertTrue(recipe.code.contains("testTyping"))

        try write("apps/Other/Tests/PageTests.swift", "import StateUI")
        try write(guide, page.replacingOccurrences(of: "apps/Desk", with: "apps/Other"))
        XCTAssertThrowsError(try builder.evidence(examples: [], declarations: []))
    }

    /// An escaped space can end a returned pattern before the next genuine call.
    func testAReturnedRegexEndsAfterAnEscapedSpace() throws {
        let pattern = #"TextEditor(x).isEnabled(false)\ "#
        _ = try Regex(pattern)
        let code = "return /" + pattern + "/\nTextEditor(x).height(90)"
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: code), ["height"])
    }

    /// The index skips the same assigned literal that Swift compiles.
    func testAnAssignedRegexEndsAfterAnEscapedSpace() {
        let pattern = /TextEditor(x).isEnabled(false)\ /
        XCTAssertNotNil("TextEditorx.isEnabledfalse ".wholeMatch(of: pattern))
        let source = #"let pattern = /TextEditor(x).isEnabled(false)\ /"#
        XCTAssertTrue(ReferenceBuilder.members(calledOn: "TextEditor", in: source).isEmpty,
                      "the assigned literal contributed a call")
    }

    /// A later division on the same line cannot close an operator argument.
    func testAnOperatorValueEndsBeforeALaterDivision() {
        let code = "let size = [2, 4].reduce(32, /); TextEditor(x).height(size / 2)"
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: code), ["height"])
    }

    /// A MEMBER ADDED TO A TYPE OF THE MODELS' MODULE keeps what is written over it: the record names it under that module,
    /// the compiler's graph by the type alone.
    func testAMemberAddedToAModelsTypeKeepsItsDocumentation() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("reference-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let (graphs, api) = (root.appendingPathComponent("graphs"), root.appendingPathComponent("lib/StateUI/exports/api"))
        for folder in [graphs, api] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let graph: [String: Any] = ["symbols": [[
            "pathComponents": ["LocalDate", "memberValue"],
            "declarationFragments": [["spelling": "var memberValue: MemberValue { get }"]],
            "docComment": ["lines": [["text": "Year, month and day."]]],
        ] as [String: Any]]]
        try JSONSerialization.data(withJSONObject: graph)
            .write(to: graphs.appendingPathComponent("StateUI@StateUIFoundation.symbols.json"))
        let line = "swift.property @StateUIFoundationLocalDate.memberValue: var memberValue: MemberValue { get }\n"
        for (name, text) in [("StateUI", ""), ("StateUI.extending", line), ("StateUIFoundation", ""), ("StateUITesting", "")] {
            try Data(text.utf8).write(to: api.appendingPathComponent(name + ".txt"))
        }
        XCTAssertEqual(try ReferenceBuilder(root: root).symbols(graphs: graphs).map(\.documentation), ["Year, month and day."])
    }

    /// A SAMPLE SHOWS A MEMBER CALLED ON ITS RECEIVER: `TextEditor.isEnabled` links the sample writing it on an
    /// editor, never one where a button wears it beside an editor.
    func testASampleShowsAMemberCalledOnItsReceiver() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("reference-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let controls = root.appendingPathComponent("docs/controls")
        let samples = root.appendingPathComponent("apps/Gallery/Sources/Samples")
        for folder in [controls, samples] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let row = "<tbody><tr></tr><tr><td><code>isEnabled</code></td><td>property</td><td>Bool</td><td>native</td><td>✓</td>"
        try Data(row.utf8).write(to: controls.appendingPathComponent("TextEditor.md"))
        for (id, body) in [("buttons", "TextEditor($words)\nButton(\"Save\") {}.isEnabled(false)"),
                           ("editor", "TextEditor($words)\n    // a comment\n    .height(96).isEnabled(false)")] {
            try Data("static let id = \"\(id)\"\n\(body)".utf8).write(to: samples.appendingPathComponent(id + ".swift"))
        }
        let proof = try ReferenceBuilder(root: root).evidence(examples: [], declarations: [])
        XCTAssertEqual(proof.gallery["TextEditor.isEnabled"], ["editor"])
    }

    /// The members a chain calls: past arguments, strings and trailing closures, and no member of another chain.
    func testTheMembersAChainCalls() {
        let source = #"VStack { TextEditor($draft, label: "a ) .fake").font(.body) { x }.isEnabled(on) } .padding(4)"#
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source), ["font", "isEnabled"])
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "Editor", in: source), [], "a name inside another is none")
    }

    /// A COMMENT OR A STRING CALLS NOTHING: their text is blanked before the chains are read - an interpolation, and
    /// what follows a raw string, are code again.
    func testACommentOrAStringCallsNothing() {
        let sample = #"""
            // TextEditor($words).isEnabled(false)
            /* TextEditor($words).tooltip("a") */
            let help = "TextEditor($words).isEnabled(false)"
            let raw = #"TextEditor($w).padding(1) "quoted" "#
            let shown = "\(TextEditor($words).font(.body))"
            TextEditor($words).height(90)
            Button("Go") {}.isEnabled(false)
            """#
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: sample), ["font", "height"])
    }

    /// A LINE COMMENT ENDS AT ANY NEWLINE: on a checkout whose lines end CRLF, the next line is code.
    func testALineCommentEndsAtAnyNewline() {
        let source = "// TextEditor($words).padding(10)\r\nTextEditor($words).isEnabled(false)\r\n"
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source), ["isEnabled"])
    }

    /// AN INTERPOLATION ENDS ITS CHAIN: what follows the string is the string's, not the call inside it.
    func testAnInterpolationEndsItsChain() {
        let members = ReferenceBuilder.members(calledOn: "TextEditor", in: #"let result = "\(TextEditor($words).height(90))".isEmpty"#)
        XCTAssertEqual(members, ["height"])
    }

    /// A REGEX LITERAL IS TEXT: a quote inside one opens no string, so the comment after it stays a comment.
    func testARegexLiteralIsText() {
        let source = ##"""
            let quote = #/"/#
            let words = /a"b/
            // " is a quote. TextEditor($words).isEnabled(false)
            TextEditor($words).height(90)
            let half = width / 2 // TextEditor($w).padding(1)
            """##
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source), ["height"])
    }

    /// One quote in a raw regex cannot open a string through the following comment.
    func testARawRegexEndsBeforeTheFollowingComment() {
        let source = ##"""
            let quote = #/"/#
            // " TextEditor($words).isEnabled(false)
            TextEditor($words).height(90)
            """##
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source), ["height"])
    }

    /// A returned literal contributes no calls to the sample index.
    func testAReturnedBareRegexIsNotACall() {
        func pattern() -> Regex<(Substring, Substring, Substring)> { return /TextEditor(x).isEnabled(false)/ }
        _ = pattern()
        let source = """
            func pattern() -> Regex<(Substring, Substring, Substring)> { return /TextEditor(x).isEnabled(false)/ }
            TextEditor($words).height(90)
            """
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source).sorted(), ["height"])
    }

    /// A function argument can be the division operator itself.
    func testADivisionOperatorValueDoesNotBeginARegex() {
        XCTAssertEqual([2, 4].reduce(32, /), 4)
        let source = """
            let size = [2, 4].reduce(32, /)
            TextEditor($words).height(90)
            """
        XCTAssertEqual(ReferenceBuilder.members(calledOn: "TextEditor", in: source), ["height"])
    }
}
