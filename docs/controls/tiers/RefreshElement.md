<!-- Run stateui repo docs update to render this page from the contracts and the host verdicts in lib/StateUI/exports/marks. -->

# RefreshElement

An element the user pulls to refresh what it shows - a scroller, a list.

```swift
@State var refreshing = false
@State var rows = ["First"]
@State var fetched = 0

ItemsView(rows) { Text($0) }
    .isRefreshing($refreshing)
    .onRefreshRequested {
        fetched += 1
        rows.insert("Fresh \(fetched)", at: 0)
        refreshing = false
    }
```

## Pulled for what is new

A [ScrollView](../ScrollView.md) and an [ItemsView](../ItemsView.md) offer the platform's pull once they hear it
with `.onRefreshRequested`. `.isRefreshing` holds the spinner: the pull writes true before the handler runs, and you
write false when what is shown is fresh.

```swift
struct Inbox: View {
    @State private var mail = ["Welcome"]
    @State private var refreshing = false
    @State private var fetching = Gate(.ignoreWhileRunning)

    var body: some View {
        ItemsView(mail) { Text($0).padding(12) }
            .isRefreshing($refreshing)
            .onRefreshRequested(policy: .through(fetching), refresh)
            .toolbar {
                Button("Refresh", policy: .through(fetching), action: refresh)
            }
    }

    private func refresh() async throws {
        refreshing = true
        defer { refreshing = false }
        try await Task.sleep(for: .seconds(1))
        mail.insert("Message \(mail.count)", at: 0)
    }
}
```

- Without `.isRefreshing` the spinner goes at once, before the work is done. Without the write of false it never
  goes: `defer` writes it on every way out, an error's too.
- The pull and the button pass through one [`Gate`](../../interface/concurrency.md#one-gate-for-several). With a
  policy each, both could fetch at once, and the first to end would take the other's spinner away.
- Writing true yourself shows a refresh you began and runs no handler, so the button above calls the work itself.
- `.isRefreshEnabled(false)` withholds the pull while there is nothing to refresh.
- An empty list keeps its pull, over its `.emptyView` too.

## Where platforms differ

- An iPhone, an iPad and Android have the pull on both, and Windows on a scroller, not on a list.
- A Mac, GNOME and a browser have none. Keep the button, as above, or a menu entry.

## Its members

Worn by: [ItemsView](../ItemsView.md) · [ScrollView](../ScrollView.md)

Declared in `lib/StateUI/Core/Sources/Contracts/Mixins/RefreshElementContract.swift`.

How each of them realizes these members is on its own page.

| Member | Written | Contract value | What it is |
| --- | --- | --- | --- |
| `isRefreshEnabled` | `.isRefreshEnabled(_:)` | `Bool` | Whether the user can pull to refresh. |
| `isRefreshing` | `.isRefreshing(_:)` | `Bool` | Whether the refresh is under way - its spinner showing: the user's pull sets it, and the application ends it. |
| `refreshRequested` | `.onRefreshRequested` |  | The user pulled to refresh. |

*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, which may be another type than your modifier takes or your handler is given ([reading the table](../README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: StateUI or the platform says the member itself.
