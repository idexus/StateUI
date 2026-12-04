import StateUI

/// A search field on the navigation bar in place of the title, and the rows it filters.
struct SearchSample: SampleContent, ExampleContent {
    // listing: SearchSample
    @Environment(\.window) private var window
    /// Where the gallery is: choosing a suggestion pushes a page.
    let nav: Navigation

    /// What there is to search. A constant: the sample is about the box, and
    /// nothing here edits the list.
    private let items = ["Alpha", "Beta", "Gamma", "Delta"]

    @State private var query = ""
    // listing: end

    static let id = "search"
    static let title = "Search"
    static let summary = "A view on the navigation bar in place of the title, and the matches under it."

    // listing: SearchSample
    var body: some View {
        VStack {
            // The query and the matches are read here, so every keystroke
            // in the bar builds this closure.
            DebugInfoLabel()

            Text("Type in the box on the navigation bar; these rows follow it.")
                .fontSize(14)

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
                .fontSize(12)
                .textColor(Palette.subtle)

            Button("Clear the box")
                .isEnabled(!query.isEmpty)
                .horizontalAlignment(.center)
                .onClicked { query = "" }
        }
        .spacing(12)
        // The box goes in the page's title slot. It is an ordinary view in the
        // tree, handed the same `@State` the content reads.
        .titleView {
            TextField($query)
                .kind(.search)
                .accessibilityIdentifier("search.query")
                .accessibilityLabel("Search the list")
                .placeholder("Search the list")
                .textColor(Palette.text)
                .placeholderColor(Palette.subtle)
                .verticalAlignment(.center)
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The box is a `TextField` of the search kind declared with `.titleView { }`, the bar's title "
                + "slot, so it sits where this page's title would; the page a match pushes "
                + "wears its own. The rows under it are drawn by this page from its own "
                + "state, so they look like the app and do whatever choosing one should do.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A title view replaces the title while this page is showing, so use "
                + "the slot only when the view has a job there.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("`window.hideOnScreenKeyboard()` takes the focus off whatever holds it - the box on "
                + "the bar included. On iOS a focused search box takes over the bar, back "
                + "button and all, and unfocusing it gives the bar back.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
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
