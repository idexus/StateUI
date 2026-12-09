// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ToolbarSearchFieldContract` on a host: the page's search on its bar is typed into and submitted, what is typed
/// written to its state; the program's words are shown and heard by nobody.
@_spi(Host) public enum ToolbarSearchFieldFamily: ConformanceFamily {
    public static let name = "ToolbarSearchField"

    public static var cases: [ConformanceCase] { written.proving(ToolbarSearchFieldContract.self) }

    /// Every case written for the contract: the element, and its tiers' members its tiers' families take up.
    @MainActor static var written: [ConformanceCase] {
        [
            ConformanceCase("theUsersSearchIsWrittenAndTheProgramsIsShown", proves: [
                VerdictSubject(ToolbarSearchFieldContract.self),
                VerdictSubject(TextElementContract.text, on: ToolbarSearchFieldContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let query = State(wrappedValue: "")
                s.start { Self.page(query, beside: [Button("Tea") { query.wrappedValue = "tea" }.id("tea")]) }
                let search = try s.element("search")

                try s.perform(.type("coffee"), on: search)
                s.settle { query.wrappedValue == "coffee" }
                s.expect(query.wrappedValue, "coffee", "what is typed written to the state")

                try s.perform(.activate, on: s.element("tea"))
                try s.settle { try s.held(TextElementContract.text, on: search) == "tea" }
                s.expect(try s.held(TextElementContract.text, on: search), "tea", "the program's words shown")
                s.expect(query.wrappedValue, "tea", "and heard by nobody")
            },
            ConformanceCase("eachSubmissionIsHeardOnce", proves: [
                VerdictSubject(SubmitElementContract.submitted, on: ToolbarSearchFieldContract.self),
            ]) { s in
                let heard = Received<String>()
                s.start { Self.page(State(wrappedValue: "tea"), submitted: { heard.values.append("s") }) }
                let search = try s.element("search")

                try s.perform(.submit, on: search)
                s.settle { heard.values.count == 1 }
                try s.perform(.submit, on: search)
                s.settle { heard.values.count == 2 }
                s.turn()
                s.expect(heard.values, ["s", "s"], "each submission once")
            },
            MemberCases.holds(PlaceholderElementContract.placeholder, on: Self.name, "Search", then: "Find"),
            MemberCases.holds(EnabledElementContract.isEnabled, on: Self.name, false, then: true),
            MemberCases.holds(SubmitElementContract.submitLabel, on: Self.name, .search, then: .go),
        ]
    }

    /// A page inside a navigation stack whose bar searches `query`, `submitted` heard, with what stands `beside` its
    /// words.
    @MainActor
    static func page(
        _ query: State<String>, beside: [any View] = [], submitted: @escaping @MainActor () -> Void = {}
    ) -> some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            DeclaringPage(beside: beside, search: { SearchField(query.projectedValue).onSubmitted(submitted).id("search") })
        } destination: { _ in Text("Pushed") }
    }
}
