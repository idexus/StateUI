import StateUI

/// A search box on the page, narrowing a list as the user types.
struct SearchFieldSample: SampleContent, ExampleContent {
    // listing: SearchFieldSample
    @State private var query = ""
    @State private var searched = ""
    @State private var clears = true
    // listing: end

    static let id = "searchField"
    static let title = "SearchField"
    static let summary = "A TextField that says what it is for, on the page rather than in the navigation bar."

    // listing: SearchFieldSample
    var body: some View {
        VStack {
            // The list below is filtered from `query`, so every keystroke builds
            // this closure; the field itself is handed the state.
            DebugInfoLabel()

            // Every keystroke lands on `query`; `.onSubmitted` hears the
            // keyboard's search key, and `.showsClearButton($clears)` keeps or
            // drops the button that empties the field.
            SearchField($query)
                .showsClearButton($clears)
                .accessibilityIdentifier("searchBar.query")
                .accessibilityLabel("Search the list")
                .placeholder("Search the list")
                .onSubmitted { searched = query }

            Toggle("Its clear button", isOn: $clears).kind(.switch)
                .accessibilityIdentifier("searchBar.clears")

            VStack {
                ForEach(matches) { item in
                    Text(item)
                        .font(.size(15))
                        .padding(horizontal: 8, vertical: 4)
                        .id(item)
                }
            }
            .spacing(4)

            Text(searched.isEmpty
                ? "Type to narrow the list, then press the keyboard's search key."
                : "Searched for: \(searched)")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Every edit lands on `query`, and `.onSubmitted` hears the user say "
                + "they mean it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Type something: where the platform draws a clear button, it appears once "
                + "there is text to clear; the switch drops it where the platform's search field "
                + "lets it go.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The icons are the platform's, and a `SearchField` has no picture to put "
                + "in their place.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("This is the box that lives IN a page. The same control goes ON the "
                + "navigation bar as a page's title view - see Search, in the Navigation "
                + "group.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: SearchFieldSample
    /// What the query matches, or everything when there is no query - a search
    /// box that hides the list until something is typed says nothing about the
    /// list.
    private var matches: [String] {
        let items = ["Alpha", "Alma", "Beta", "Gamma", "Delta"]

        return query.isEmpty
            ? items
            : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
    }
    // listing: end
}
