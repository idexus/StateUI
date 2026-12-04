// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextSpanContract` on a host: a span is its label's words, run by run, each changing as the tree changes it, behind
/// the color the tree gives it.
@_spi(Host) public enum TextSpanFamily: ConformanceFamily {
    public static let name = "TextSpan"

    public static var cases: [ConformanceCase] { written.proving(TextSpanContract.self) }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("aTextsSpansAreItsWordsRunByRun", proves: [
                VerdictSubject(TextSpanContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: "TextSpan")]) { s in
                s.start {
                    VStack {
                        Text().spans {
                            TextSpan("let ")
                            TextSpan("x")
                            TextSpan(" = 1")
                        }.id("label")
                    }
                }

                s.expect(try s.held(TextElementContract.text, on: s.element("label")), "let x = 1")
                let spans = s.elements(ofType: TextSpanContract.nodeType)
                s.expect(try spans.map { try s.held(TextElementContract.text, on: $0) }, ["let ", "x", " = 1"],
                         "a span a run")
            },
            ConformanceCase("aSpanTheTreeChangesChangesItsRun", proves: [
                VerdictSubject(TextSpanContract.self),
            ], needs: [VerdictSubject(TextElementContract.text, on: "TextSpan"), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let changed = State(wrappedValue: false)
                s.start {
                    VStack {
                        Text().spans {
                            TextSpan("let ")
                            TextSpan(changed.wrappedValue ? "y" : "x")
                        }.id("label")
                        Button("Change").onClicked { changed.wrappedValue = true }.id("change")
                    }
                }
                let label = try s.element("label")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(TextElementContract.text, on: label) == "let y" }
                s.expect(try s.held(TextElementContract.text, on: label), "let y")
            },
            ConformanceCase("oneOfTwoAlikeRunsChangesAndLeaves", proves: [
                VerdictSubject(TextSpanContract.self),
            ], needs: [
                VerdictSubject(TextElementContract.text, on: "TextSpan"),
                VerdictSubject(FontElementContract.fontWeight, on: "TextSpan"),
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let second = State(wrappedValue: "📌")
                let shows = State(wrappedValue: true)
                s.start {
                    VStack {
                        Text().spans {
                            TextSpan("📌").fontWeight(.regular)
                            if shows.wrappedValue {
                                TextSpan(second.projectedValue).fontWeight(.bold)
                            }
                            TextSpan("!").fontWeight(.regular)
                        }.id("label")
                        Button("Change").onClicked { second.wrappedValue = "e\u{301}📌" }.id("change")
                        Button("Remove").onClicked { shows.wrappedValue = false }.id("remove")
                    }
                }
                let label = try s.element("label")
                // Each run's words and weight, read over the letters the host stands it on.
                let runs = {
                    try s.elements(ofType: TextSpanContract.nodeType).map { run -> String in
                        let words = try s.held(TextElementContract.text, on: run) ?? "?"
                        let weight = try s.held(FontElementContract.fontWeight, on: run)
                        return "\(words) \(weight == .bold ? "bold" : weight == .regular ? "regular" : "\(String(describing: weight))")"
                    }
                }

                try s.settle { try s.held(TextElementContract.text, on: label) == "📌📌!" }
                s.expect(try runs(), ["📌 regular", "📌 bold", "! regular"], "two alike runs, each its own look")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(TextElementContract.text, on: label) == "📌e\u{301}📌!" }
                s.expect(try s.held(TextElementContract.text, on: label), "📌e\u{301}📌!", "the second run's words alone")
                s.expect(try runs(), ["📌 regular", "e\u{301}📌 bold", "! regular"],
                         "each look over its own letters, an emoji and a combining mark counted as the platform counts")

                try s.perform(.activate, on: s.element("remove"))
                try s.settle { try s.held(TextElementContract.text, on: label) == "📌!" }
                s.expect(try runs(), ["📌 regular", "! regular"], "the run gone, the next over its own letters")
            },
        ]
    }
}
