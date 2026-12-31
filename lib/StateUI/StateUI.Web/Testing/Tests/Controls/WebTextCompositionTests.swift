// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// Words an input method composes in a field or an editor stay composed through their own report, the state's
/// patch and the view's move to another holder: one field all along, the keyboard in it, no selection told while they
/// stay marked - the state bound to it keeps the caret it had - and once committed the composed words stand once and
/// the caret after them is told once; committed as they stand too. The browser composes them (`Input.imeSetComposition`), so the suite runs it in one
/// (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebTextCompositionTests: XCTestCase {
    /// The field `e` is, or holds.
    private static let input = "(e.matches('input, textarea') ? e : e.querySelector('input, textarea'))"

    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testAFieldsCompositionSurvivesItsReportAndTheFieldsMove() throws {
        for commit in ["漢", "か"] { try composeAndMove(editor: false, commit: commit) }
    }

    func testAnEditorsCompositionSurvivesItsReportAndTheEditorsMove() throws {
        for commit in ["漢", "か"] { try composeAndMove(editor: true, commit: commit) }
    }

    private func composeAndMove(editor: Bool, commit: String) throws {
        let left = State(wrappedValue: true)
        let words = State(wrappedValue: "AB")
        let range = State(wrappedValue: TextSelection())
        var texts: [String] = []
        var selections: [TextSelection] = []
        @ViewBuilder func field() -> some View {
            if editor {
                TextEditor(words.projectedValue).selection(range.projectedValue)
                    .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }.id("composed")
            } else {
                TextField(words.projectedValue).selection(range.projectedValue)
                    .onTextChanged { texts.append($0) }.onSelectionChanged { selections.append($0) }.id("composed")
            }
        }
        let host = WebRuntime.running {
            HStack {
                VStack { if left.wrappedValue { VStack { field() }.id("opening") } }
                VStack { if !left.wrappedValue { VStack { field() }.id("opening") } }
            }
            .identityScope(keeping: ["opening"])
        }
        defer { host.finish() }
        host.step()
        let view = try XCTUnwrap(host.views(WebTextInputView.self).first)
        try WebBrowser.run("\(Self.input).focus(); \(Self.input).setSelectionRange(1, 1); window.composedEnded = 0; "
            + "\(Self.input).addEventListener('compositionend', () => window.composedEnded += 1)", on: view.node)
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1))
        texts.removeAll()
        selections.removeAll()

        WebBrowser.ask([("compose", .words("か"))])
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(try held(view.node), "AかB")
        XCTAssertEqual(words.wrappedValue, "AかB", "the words told as they are composed")
        XCTAssertEqual(try ended(), 0, "the report's round trip leaves the composition open")
        XCTAssertEqual(selections, [], "no caret told inside marked words")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 1), "the state keeps the caret it had")
        for side in [false, true] {
            left.wrappedValue = side
            for _ in 0..<3 { host.step() }
            let moved = side ? "back" : "across"
            XCTAssertIdentical(host.views(WebTextInputView.self).first, view, moved)
            XCTAssertTrue(try WebBrowser.truth("document.activeElement === \(Self.input)", on: view.node), moved)
            XCTAssertEqual(try held(view.node), "AかB", moved)
            XCTAssertEqual(try ended(), 0, "moved \(moved), the composition stays open")
            XCTAssertEqual(selections, [], moved)
        }

        WebBrowser.ask([("insertText", .words(commit))])
        for _ in 0..<3 { host.step() }
        let committed = "A\(commit)B"
        XCTAssertEqual(try ended(), 1)
        XCTAssertEqual(try held(view.node), committed)
        XCTAssertEqual(words.wrappedValue, committed)
        XCTAssertEqual(texts.first, "AかB")
        XCTAssertEqual(texts.last, committed)
        XCTAssertEqual(selections, [TextSelection(start: 2)], "committed \(committed): the caret after it, once")
        XCTAssertEqual(range.wrappedValue, TextSelection(start: 2))
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === \(Self.input)", on: view.node))
    }

    private func held(_ node: Int32) throws -> String? {
        try WebBrowser.evaluate("\(Self.input).value", on: node)
    }

    private func ended() throws -> Double? {
        try WebBrowser.number("window.composedEnded", on: 0)
    }
}
