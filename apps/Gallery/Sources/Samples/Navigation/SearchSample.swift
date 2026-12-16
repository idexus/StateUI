import StateUI

/// A toolbar search field filters the rows on its page.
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
    static let summary = "Search by the first letters of a name, then open a match."

    // listing: SearchSample
    var body: some View {
        VStack {
            // The query and the matches are read here, so every keystroke
            // in the bar builds this closure.
            DebugInfoLabel()

            Text("Try “Be” in the toolbar search field.")
                .font(.size(14))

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
        .toolbar {
            SearchField($query)
                .accessibilityIdentifier("search.query")
                .placeholder("Search the list")
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("The toolbar search and the rows share one query. Clear it from the page to show every row again.")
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
