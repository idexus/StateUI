import StateUI

/// A `SearchField` on the bar it is written on - the page's top bar, the bar at its foot, a toolbar in its content -
/// and the rows it filters.
struct BarSearchSample: SampleContent, ExampleContent {
    // listing: BarSearchSample
    /// What there is to search.
    private let items = ["Alpha", "Beta", "Gamma", "Delta"]

    @State private var query = ""
    @State private var edge = ToolbarEdge.searchEdge
    @State private var collapses = false
    // listing: end

    static let id = "bar-search"
    static let title = "Search on the bar"
    static let summary = "A search on the bar it is written on, at the page's top or its foot, and the rows it filters."

    /// The bar is the sample: its title at the start, the search after it.
    static let titlePosition = TitlePosition.start

    // listing: BarSearchSample
    var body: some View {
        VStack {
            Text("Search from the bar; these rows follow it.")
                .font(.size(14))

            Picker([ToolbarEdge.top, .bottom], selection: $edge) { $0 == .top ? "Top bar" : "Foot" }
                .accessibilityLabel("Bar")
                .kind(.segmented)
            SwitchRow("Always a magnifier", $collapses)

            VStack {
                ForEach(matches) { item in
                    Text(item).font(.size(15))
                }
            }
            .spacing(6)

            Text(matches.isEmpty ? "Nothing matches \"\(query)\"" : "\(matches.count) of \(items.count) shown")
                .font(.size(12))
                .textColor(Palette.subtle)

            // A toolbar in content has a search of its own, among its items.
            Toolbar {
                Button("Clear") { query = "" }
                    .isEnabled(!query.isEmpty)
                SearchField($query)
                    .placeholder("Search here too")
                    .collapses(collapses ? .always : .automatic)
                    .accessibilityIdentifier("bar-search.inline")
            }
        }
        .spacing(12)
        // It stands on the bar it is written on: `.searchEdge` is the one the platform searches a page from, the
        // foot on an iPhone, the top elsewhere.
        .toolbar(edge) {
            SearchField($query)
                .placeholder("Search the list")
                .collapses(collapses ? .always : .automatic)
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
            Text("The field is a `SearchField` written in `.toolbar(edge) { }`: it stands on that bar as the platform's "
                + "own searches do. The page begins with `.searchEdge`, the bar the platform searches a page from. What "
                + "is typed lands on the state; the button writes the state, and the field shows it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Where a bar has little room its search folds into a magnifier, which opens it across the bar; "
                + "`.collapses(.always)` folds it however wide the bar.")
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
