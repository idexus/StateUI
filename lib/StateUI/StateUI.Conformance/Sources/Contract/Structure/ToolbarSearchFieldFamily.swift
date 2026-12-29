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
            ConformanceCase("aSearchStandsOnTheBarItIsWrittenOn", proves: [
                VerdictSubject(ToolbarSearchFieldContract.self), VerdictSubject(ToolbarGroupContract.barEdge),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                for (place, bar) in [(BarPlace.top, "the page's top bar"), (.foot, "the bar at the page's foot"), (.content, "a toolbar in content")] {
                    let query = State(wrappedValue: "")
                    s.start { SearchedPage(query: query.projectedValue, place: place) }
                    let search = try s.element("search")
                    try s.settle { try s.bar(showing: search) == place }
                    s.expect(try s.bar(showing: search), place, "it stands on \(bar), and no other")
                    try s.perform(.type("coffee"), on: search)
                    s.settle { query.wrappedValue == "coffee" }
                    s.expect(query.wrappedValue, "coffee", "typed on \(bar)")

                    try s.perform(.activate, on: s.element("tea"))
                    try s.settle { try s.held(TextElementContract.text, on: search) == "tea" }
                    s.expect(try s.held(TextElementContract.text, on: search), "tea", "the program's words on \(bar)")
                }
            },
            ConformanceCase("aSearchThatAlwaysCollapsesIsItsMagnifier", proves: [
                VerdictSubject(ToolbarSearchFieldContract.collapses),
            ]) { s in
                for place in [BarPlace.top, .content] {
                    s.start {
                        SearchedPage(query: State(wrappedValue: "").projectedValue, place: place, collapses: .always)
                    }
                    let search = try s.element("search")
                    try s.settle { try s.bar(showing: search) == place }
                    s.expect(try s.bar(showing: search), place, "shown there, folded as it is")
                    try s.settle { try s.held(ToolbarSearchFieldContract.collapses, on: search) == .always }
                    s.expect(
                        try s.held(ToolbarSearchFieldContract.collapses, on: search), .always,
                        place == .content ? "in a toolbar in content" : "on the page's bar")
                }
            },
            // A search that began with words stands open with nobody having pressed its magnifier: emptied under the user, it
            // keeps the keyboard and the next words, though its bar is fitted again meanwhile.
            ConformanceCase("aSearchEmptiedUnderTheUserStaysOpen", proves: [
                VerdictSubject(TextElementContract.text, on: ToolbarSearchFieldContract.self),
            ], needs: [VerdictSubject(ToolbarSearchFieldContract.collapses)]) { s in
                let query = State(wrappedValue: "a")
                s.start { ClearedSearch(query: query.projectedValue) }
                let search = try s.element("search")
                try s.settle { try s.held(TextElementContract.text, on: search) == "a" }
                try s.perform(.focus, on: search)
                try s.settle { try s.focused(search) }
                s.expect(try s.focused(search), true, "the user reached the field")

                try s.perform(.type(""), on: search)
                s.settle { query.wrappedValue.isEmpty }
                for _ in 0..<5 { s.turn() }
                s.expect(query.wrappedValue, "", "the last letter taken off")
                s.expect(try s.focused(search), true, "the field let the keyboard go at its last letter")

                try s.perform(.type("b"), on: search)
                s.settle { query.wrappedValue == "b" }
                s.expect(query.wrappedValue, "b", "the next letter")
                s.expect(try s.focused(search), true)

                try s.perform(.pressKeys(KeyboardShortcut(.escape, modifiers: [])), on: search)
                try s.settle { try query.wrappedValue.isEmpty && !s.focused(search) }
                s.expect(query.wrappedValue, "", "Escape cleared the filter")
                s.expect(try s.focused(search), false, "Escape ended editing")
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

/// A toolbar in content whose search always collapses, beside a button that follows the query.
private struct ClearedSearch: View {
    let query: Binding<String>

    var body: some View {
        VStack {
            Toolbar {
                Button("Clear") { query.wrappedValue = "" }.isEnabled(!query.wrappedValue.isEmpty)
                SearchField(query).collapses(.always).id("search")
            }
            .width(320)
        }
    }
}

/// A page searched on a bar of its own: at its foot - on its top bar where the search always collapses - or on a
/// toolbar in its content.
private struct SearchedPage: View {
    let query: Binding<String>
    let place: BarPlace
    var collapses: SearchCollapse?

    var body: some View {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            VStack {
                Button("Tea") { query.wrappedValue = "tea" }.id("tea")
                if place == .content { Toolbar { search } }
            }
            .toolbar(place == .foot ? .bottom : .top) { if place != .content { search } }
        } destination: { _ in Text("Pushed") }
    }

    private var search: SearchField {
        let field = SearchField(query).id("search")
        return collapses.map { field.collapses($0) } ?? field
    }
}
