// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `TextSpansContract` on a host: a label given spans shows their words in place of its own, and its own again once the
/// tree takes them away; assistive technology meets and names it as it does a label of the same words.
@_spi(Host) public enum TextSpansFamily: ConformanceFamily {
    public static let name = "TextSpans"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aTextsSpansStandInPlaceOfItsOwnWords", proves: [
                VerdictSubject(TextSpansContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let spanned = State(wrappedValue: true)
                s.start {
                    VStack {
                        if spanned.wrappedValue {
                            Text("own").spans { TextSpan("runs") }.id("words")
                        } else {
                            Text("own").id("words")
                        }
                        Button("Plain").onClicked { spanned.wrappedValue = false }.id("change")
                    }
                }
                s.expect(try s.held(TextElementContract.text, on: s.element("words")), "runs")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.held(TextElementContract.text, on: s.element("words")) == "own" }
                s.expect(try s.held(TextElementContract.text, on: s.element("words")), "own", "its own words again")
            },
            // The runs bring the label's words after it is made: assistive technology meets it all the same.
            ConformanceCase("aTextOfRunsIsMetAsATextOfItsWordsIs", proves: [VerdictSubject(TextSpansContract.self)]) { s in
                s.start {
                    VStack {
                        Text("Sold out").id("plain")
                        Text().spans {
                            TextSpan("Sold ")
                            TextSpan("out").fontWeight(.bold)
                        }
                        .id("runs")
                    }
                }
                let met = { (id: String) in try s.held(VisualElementContract.accessibilityPresence, on: s.element(id)) }
                let named = { (id: String) in try s.held(VisualElementContract.accessibilityLabel, on: s.element(id)) }

                try s.settle { try met("runs") == met("plain") }
                s.expect(try met("runs"), try met("plain"), "met as a label of its words is")
                s.expect(try named("runs"), try named("plain"), "named as it is")
            },
        ]
    }
}
