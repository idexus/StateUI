import StateUI

/// A list pulled down for what is new: fresh items arrive at its top.
private struct RefreshingList: ExampleContent {
    // listing: RefreshingList
    @State private var items = ["Weekly notes", "Old news"]
    @State private var refreshing = false
    @State private var fetched = 0

    var body: some View {
        Grid {
            HStack {
                // A command refreshes too, the list's spinner showing as it does for a pull.
                Button("Refresh", policy: .ignoreWhileRunning) { try await fetch() }
                    .isEnabled(!refreshing)

                Button("Clear") { items = [] }

                Text(refreshing ? "Refreshing" : items.count == 1 ? "1 item" : "\(items.count) items")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .alignment(vertical: .center)
            }
            .spacing(12)
            .gridRow(0)

            ItemsView(items) { item in
                Text(item)
                    .font(.size(14))
                    .padding(horizontal: 14, vertical: 10)
            }
            // An empty list keeps its pull.
            .emptyView { Text("Nothing yet").textColor(Palette.subtle) }
            .isRefreshing($refreshing)
            .onRefreshRequested(policy: .ignoreWhileRunning) { try await fetch() }
            .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(10)
    }

    /// Fetches what is new, the spinner showing until it is in.
    private func fetch() async throws {
        refreshing = true
        defer { refreshing = false }
        try await Task.sleep(for: .milliseconds(900))
        fetched += 1
        items.insert("Fresh \(fetched)", at: 0)
    }
    // listing: end

    var notes: (any View)? {
        Text("Pull the list down - or press Refresh: what is new arrives at its top.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A list the user pulls down for what is new.
struct RefreshSample: SampleContent {
    static let id = "pullToRefresh"
    static let title = "Pull to refresh"
    static let summary = "A list the user pulls down for what is new, its spinner showing until it is in."

    static let scrolls = false
    static let fills = true

    /// Listed where the platform pulls a list to refresh it: a desktop's list, and a page's on the Web, has no pull.
    static func shows(_ device: Device) -> Bool {
        device.honors(RefreshElementContract.isRefreshEnabled, on: ItemsViewContract.self)
    }

    var examples: [Example] {
        [Example(RefreshingList())]
    }
}
