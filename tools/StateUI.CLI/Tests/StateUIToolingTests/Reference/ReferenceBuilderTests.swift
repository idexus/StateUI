// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

/// What the reference links a member to: its dictionary row and the Gallery samples calling it.
final class ReferenceBuilderTests: XCTestCase {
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
        let proof = try ReferenceBuilder(root: root).evidence(examples: [])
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
}
