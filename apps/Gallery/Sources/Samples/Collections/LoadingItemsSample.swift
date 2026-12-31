import StateUI

/// A list that asks for thirty more as the user nears its end.
private struct LoadingList: ExampleContent {
    // listing: LoadingList
    @State private var first = 0
    @State private var count = 30
    @State private var visible: [Int] = []
    @State private var loading = false

    var body: some View {
        Grid {
            DebugInfoLabel()
                .gridRow(0)

            HStack {
                Button("Start over", action: startOver)
                    .isEnabled(first != 0 || count > 30)

                Button("Earlier") {
                    first -= 50
                    count += 50
                }
                Button("Other items") { first += 1000 }

                Text(loading ? "Loading" : "\(count) items, \(visible.count) visible")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .alignment(vertical: .center)
            }
            .spacing(12)
            .wraps(true)
            .gridRow(1)

            ItemsView(first..<first + count) { number in
                Text("Item \(number + 1)")
                    .font(.size(14))
                    .padding(horizontal: 14, vertical: 10)
            }
            .onVisibleItemsChanged { visible = $0 }
            .preservesScrollPosition(true)
            // Within five items of the end, thirty more up to three hundred - one load at a time:
            // reaching the end again while one runs lets that go. Other items
            // swaps them for as many others, and the end asks again.
            .onEndReached(within: 5, policy: .ignoreWhileRunning) {
                guard count < 300 else { return }

                loading = true
                try await Task.sleep(for: .milliseconds(400))
                count += max(0, min(30, 300 - count))
                loading = false
            }
            .gridRow(2)
        }
        .rows(.automatic, .automatic, .fill)
        .rowSpacing(10)
    }

    private func startOver() {
        first = 0
        count = 30
    }
    // listing: end

    var notes: (any View)? {
        Text("Scroll towards the end: thirty more arrive, up to three hundred. Other items swaps them, and the end asks again.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A short list in a room that opens: its end is reached once its rows show, not before.
private struct ShortList: ExampleContent {
    // listing: ShortList
    @State private var shown = false
    @State private var asked = 0

    var body: some View {
        VStack {
            HStack {
                Toggle("Show the list", isOn: $shown).kind(.switch)
                    .accessibilityIdentifier("loading.short.shown")

                Text("asked \(asked) times")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .accessibilityIdentifier("loading.short.asked")
                    .alignment(vertical: .center)
            }
            .spacing(12)

            // Three items, all within five of the end - but while the list
            // has no room, it shows none of them, and no end is reached.
            ItemsView(0..<3) { number in
                Text("Item \(number + 1)")
                    .font(.size(14))
                    .padding(horizontal: 14, vertical: 10)
            }
            .onEndReached(within: 5) { asked += 1 }
            .height(shown ? 160 : 0)
        }
        .spacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("The list stands with no room until the switch shows it: three items, every one within five of the "
            + "end, and still no end is reached while none of them shows - the end comes once the rows do.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A list that grows as the user reads.
struct LoadingItemsSample: SampleContent {
    static let id = "loadingItems"
    static let title = "Loading more items"
    static let summary = "A list that asks for more as the user nears its end."

    static let scrolls = false
    static let fills = true

    var examples: [Example] {
        [Example(LoadingList()), Example(ShortList())]
    }
}
