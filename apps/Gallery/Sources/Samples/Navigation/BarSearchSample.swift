import StateUI

/// A `SearchField` on the bar it is written on - a page's bar, at its top or its foot, and a toolbar in content - each
/// over the rows it filters.
struct BarSearchSample: SampleContent {
    static let id = "bar-search"
    static let title = "Search on the bar"
    static let summary = "A search on the bar it is written on - the page's, at its top or its foot, or one in content."

    /// The bar is the sample: its title at the start, the search after it.
    static let titlePosition = TitlePosition.start

    var examples: [Example] {
        [Example(PageBarSearch()), Example(ContentBarSearch())]
    }
}

/// A search on the page's own bar, at the edge the reader chooses.
struct PageBarSearch: ExampleContent {
    // listing: PageBarSearch
    /// The page's edges a bar stands at, and the one the platform searches a page from.
    private enum Place: CaseIterable {
        case searchEdge, top, bottom

        @MainActor var edge: ToolbarEdge {
            switch self {
            case .searchEdge: .searchEdge
            case .top: .top
            case .bottom: .bottom
            }
        }

        var name: String {
            switch self {
            case .searchEdge: ".searchEdge"
            case .top: ".top"
            case .bottom: ".bottom"
            }
        }
    }

    @State private var query = ""
    @State private var focused = false
    @State private var place = Place.searchEdge
    @State private var collapses = false

    var body: some View {
        VStack {
            Text(focused ? "Search is active" : "Select the search field on the bar.")
                .font(.size(14))

            Picker(Place.allCases, selection: $place) { $0.name }
                .accessibilityLabel("Bar")
                .kind(.segmented)
            SwitchRow("Always a magnifier", $collapses)

            SearchedRows(query: query)
        }
        .spacing(12)
        // It stands on the bar it is written on. `.searchEdge` is the one the platform searches a page from: the
        // foot on an iPhone, the top elsewhere.
        .toolbar(place.edge) {
            SearchField($query)
                .isFocused(into: $focused)
                .placeholder("Search the list")
                .collapses(collapses ? .always : .automatic)
                .accessibilityIdentifier("bar-search.query")
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The field reports focus before the first letter. It stands on its bar as the platform's "
                + "own searches do. The page begins with `.searchEdge`, the bar the platform searches a page from.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Open the magnifier and tap a result. An empty search folds, a filter stays visible. "
                + "Close the search or press Escape while typing to clear the filter.")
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

/// A search on a toolbar standing in content, among its other items.
struct ContentBarSearch: ExampleContent {
    // listing: ContentBarSearch
    @Environment(\.device) private var device
    @State private var query = ""
    @State private var look = BarItemLook.automatic
    @State private var collapses = false

    /// The looks this platform gives a toolbar's items, its own first.
    private var looks: [BarItemLook] {
        [.automatic, .plain, .glass, .rounded].filter {
            $0 == .automatic || device.honors(BarElementContract.barItemLook, on: ToolbarContract.self, value: $0)
        }
    }

    var body: some View {
        VStack {
            Text("Search from this toolbar; Clear takes the words away.")
                .font(.size(14))

            Toolbar {
                Button("Clear") { query = "" }
                    .isEnabled(!query.isEmpty)
                SearchField($query)
                    .placeholder("Search here")
                    .collapses(collapses ? .always : .automatic)
                    .accessibilityIdentifier("bar-search.inline")
            }
            .barItemLook(look)

            Picker(looks, selection: $look) { ".\($0)" }
                .accessibilityLabel("Look")
                .kind(.segmented)
            SwitchRow("Always a magnifier", $collapses)

            SearchedRows(query: query)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("What is typed lands on the state; the button writes the state, and the field shows it.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

// listing: PageBarSearch, ContentBarSearch
/// The rows whose names begin with what is searched for - every row while nothing is.
private struct SearchedRows: View {
    let query: String

    private let items = ["Alpha", "Beta", "Gamma", "Delta"]

    private var matches: [String] {
        query.isEmpty ? items : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
    }

    var body: some View {
        VStack {
            ForEach(matches) { Text($0).font(.size(15)) }

            Text(matches.isEmpty ? "Nothing matches \"\(query)\"" : "\(matches.count) of \(items.count) shown")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(6)
    }
}
// listing: end
