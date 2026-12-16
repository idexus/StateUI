import StateUI

/// A `SearchField` written on the page's bar - the page's search, where the platform stands one - and the rows it
/// filters.
struct BarSearchSample: SampleContent, ExampleContent {
    // listing: BarSearchSample
    /// What there is to search.
    private let items = ["Alpha", "Beta", "Gamma", "Delta"]

    @State private var query = ""
    // listing: end

    static let id = "bar-search"
    static let title = "Search on the bar"
    static let summary = "The page's search on its bar, where each platform stands one, and the rows it filters."

    /// The bar is the sample: its title at the start, the search after it.
    static let titlePosition = TitlePosition.start

    // listing: BarSearchSample
    var body: some View {
        VStack {
            Text("Search from the bar; these rows follow it.")
                .font(.size(14))

            VStack {
                ForEach(matches) { item in
                    Text(item).font(.size(15))
                }
            }
            .spacing(6)

            Text(matches.isEmpty ? "Nothing matches \"\(query)\"" : "\(matches.count) of \(items.count) shown")
                .font(.size(12))
                .textColor(Palette.subtle)

            Button("Clear the search") { query = "" }
                .isEnabled(!query.isEmpty)
                .alignment(horizontal: .center)
        }
        .spacing(12)
        // Written on the bar, the field is the page's search: a Mac's toolbar's search item, the system's search on
        // an iPhone and an iPad, the bar's search action on Android, the title bar's search box on Windows, a
        // magnifier revealing a search bar on GNOME, a search box folding into its magnifier in a browser.
        .toolbar {
            SearchField($query)
                .placeholder("Search the list")
                .accessibilityIdentifier("bar-search.query")
        }
    }

    /// The rows whose names begin with what is searched for - every row while nothing is.
    private var matches: [String] {
        query.isEmpty ? items : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The field is a `SearchField` written in `.toolbar { }`: the bar makes it the page's search, which "
                + "each platform stands where its own applications stand one. What is typed lands on the state; "
                + "the button writes the state, and the field shows it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A bar holds one search, and keeps it within reach where it has little room: a Mac keeps it in "
                + "sight as other items give way, a browser folds it into its magnifier.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("This page stands its title at the bar's start, `.pageTitlePosition(.start)`: right after the way "
                + "back, the actions and the search at the other edge.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
