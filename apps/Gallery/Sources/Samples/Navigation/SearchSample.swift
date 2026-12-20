import StateUI

/// A search field standing in the page's stack filters the rows below it; a match opens its page.
struct SearchSample: SampleContent, ExampleContent {
    // listing: SearchSample
    /// Where the gallery is: choosing a suggestion pushes a page.
    let nav: Navigation

    /// What there is to search. A constant: the sample is about the box, and
    /// nothing here edits the list.
    private let items = ["Alpha", "Beta", "Gamma", "Delta"]

    @State private var query = ""
    // listing: end

    static let id = "search"
    static let title = "Search"
    static let summary = "A search field in the page, above the rows it filters; a match opens its page."

    // listing: SearchSample
    var body: some View {
        VStack {
            // The query and the matches are read here, so every keystroke
            // in the field builds this closure.
            DebugInfoLabel()

            Text("Try “Be” in the search field.")
                .font(.size(14))

            // The field stands in the stack like any other view, above the
            // rows it filters.
            SearchField($query)
                .accessibilityIdentifier("search.query")
                .accessibilityLabel("Search the list")
                .placeholder("Search the list")

            VStack {
                ForEach(matches) { item in
                    // A row that opens a page: the chosen item rides as a VALUE
                    // of the route - `.item("Alpha")`.
                    MenuRow(item) { nav.push(.item(item)) }
                }
            }
            .spacing(2)

            Text(matches.isEmpty
                ? "Nothing matches \"\(query)\""
                : "\(matches.count) of \(items.count) shown")
                .font(.size(12))
                .textColor(Palette.subtle)

            Button("Clear the box") { query = "" }
                .isEnabled(!query.isEmpty)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("The field and the rows share one query; choose a row to open its page. For the page's search on its bar, "
            + "see Search on the bar.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }

    // listing: SearchSample
    /// What the query matches - everything when there is no query: these rows
    /// are the page's content, and an empty page under an empty box would read
    /// as a mistake.
    ///
    /// `hasPrefix` rather than `contains`, which is a choice about the RESULT
    /// and not about what compiles: matching from the start makes a short list
    /// of names narrow predictably as the user types, where a substring
    /// match keeps rows whose beginning bears no relation to the query.
    private var matches: [String] {
        query.isEmpty
            ? items
            : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
    }
    // listing: end
}
