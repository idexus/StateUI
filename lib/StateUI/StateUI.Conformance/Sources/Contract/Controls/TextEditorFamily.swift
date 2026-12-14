// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextEditorContract` on a host: an editor's lines are heard as typed, within their bound, it grows with its
/// words only where it is told to, and nothing sizing it, it stands at least a line tall.
@_spi(Host) public enum TextEditorFamily: ConformanceFamily {
    public static let name = "TextEditor"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("TextEditor"),
            ConformanceCase("anEditorsLinesAreHeardWithinTheirBound", proves: [
                VerdictSubject(TextEditorContract.self),
            ], needs: [
                VerdictSubject(TextElementContract.text, on: TextEditorContract.self),
                VerdictSubject(TextInputContract.textChanged, on: TextEditorContract.self),
                VerdictSubject(TextInputContract.maximumLength, on: TextEditorContract.self),
            ]) { s in
                let words = State(wrappedValue: "")
                let heard = Received<String>()
                s.start {
                    VStack {
                        TextEditor(words.projectedValue).maximumLength(5).onTextChanged { heard.values.append($0) }
                            .id("editor")
                    }
                }
                let editor = try s.element("editor")

                try s.perform(.type("one\ntwo"), on: editor)
                s.settle { !heard.values.isEmpty }
                s.turn()

                s.expect(words.wrappedValue, "one\nt")
                s.expect(try s.held(TextElementContract.text, on: editor), "one\nt")
                s.expect(heard.values, ["one\nt"], "heard once, as the bound left the words")
            },
            ConformanceCase("anEditorGrowsWithItsWordsOnlyWhereItIsToldTo", proves: [
                VerdictSubject(TextEditorContract.growsWithText),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let words = State(wrappedValue: "one")
                let (growing, fixed) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        TextEditor(words.projectedValue).growsWithText(true).width(200)
                            .onEvent(ViewContract.layoutFrameChanged) { growing.values.append($0) }.id("growing")
                        TextEditor(words.projectedValue).growsWithText(false).width(200)
                            .onEvent(ViewContract.layoutFrameChanged) { fixed.values.append($0) }.id("fixed")
                        Button("More") { words.wrappedValue = "one\ntwo\nthree\nfour\nfive" }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                s.settle { !growing.values.isEmpty && !fixed.values.isEmpty }
                let before = (growing.values.last?[3] ?? 0, fixed.values.last?[3] ?? 0)

                try s.perform(.activate, on: s.element("change"))
                s.settle { (growing.values.last?[3] ?? 0) > before.0 * 1.5 }
                s.expect((growing.values.last?[3] ?? 0) > before.0 * 1.5, true, "grown with its words")
                s.expect(fixed.values.last?[3] ?? 0, before.1, within: 0.5, "a line's height, however many it holds")
            },
            MemberCases.holds(TextEditorContract.growsWithText, on: "TextEditor", false, then: true),
            ConformanceCase("anEditorNothingSizesStandsAtLeastALineTall", proves: [
                VerdictSubject(TextEditorContract.self),
            ]) { s in
                let (editor, line) = (Received<[Double]>(), Received<[Double]>())
                s.start {
                    VStack {
                        Text("one").onEvent(ViewContract.layoutFrameChanged) { line.values.append($0) }.id("line")
                        TextEditor(State(wrappedValue: "one\ntwo\nthree").projectedValue).width(200)
                            .onEvent(ViewContract.layoutFrameChanged) { editor.values.append($0) }.id("editor")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                let (tall, oneLine) = ({ editor.values.last?[3] ?? 0 }, { line.values.last?[3] ?? 0 })
                s.settle { oneLine() > 0 && tall() >= oneLine() - 0.5 }
                s.expect(tall() >= oneLine() - 0.5, true, "a line tall at least: \(tall()) beside a line of \(oneLine())")
            },
        ]
    }
}
