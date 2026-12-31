import StateUI

// listing: RowEditingSample
/// A row kept as a value - what a file holds, or a scene keeps.
private struct Chore {
    let id: Int
    var title: String
    var done = false
}

/// The rows of a list that reorders: every control shows its value, and its
/// event writes the user's change into the row of that identity - which
/// builds this again.
private struct KeptChores: View {
    @State private var chores = [Chore(id: 1, title: "Dishes"), Chore(id: 2, title: "Laundry", done: true)]
    @State private var selectedChoreID: Int? = 1
    @State private var refreshing = false

    var body: some View {
        Grid {
            VStack {
                SectionTitle("A list's row and its event")
                DebugInfoLabel()
            }
            .spacing(8)
            .gridRow(0)

            ItemsView(chores, id: \.id) { chore in
                Text(chore.done ? "\(chore.title) ✓" : chore.title)
                    .padding(horizontal: 14, vertical: 10)
            }
            .selection($selectedChoreID)
            .isRefreshing($refreshing)
            .onRefreshRequested(policy: .ignoreWhileRunning) {
                defer { refreshing = false }
                try await Task.sleep(for: .seconds(1))
            }
            .gridRow(1)

            VStack {
                if let chore = chores.first(where: { $0.id == selectedChoreID }) {
                    TextField(chore.title)
                        .accessibilityLabel("Chore")
                        .onTextChanged { title in edit(chore.id) { $0.title = title } }

                    Toggle("Done", isOn: chore.done).kind(.checkbox)
                        .onToggled { done in edit(chore.id) { $0.done = done } }
                }
            }
            .spacing(8)
            .gridRow(2)
        }
        .rows(.automatic, .fill, .automatic)
        .rowSpacing(10)
    }

    /// The chore of `id`, changed in place - found by its identity, never by
    /// where it stands.
    private func edit(_ id: Int, _ change: (inout Chore) -> Void) {
        if let row = chores.firstIndex(where: { $0.id == id }) { change(&chores[row]) }
    }
}
// listing: end

/// A row of a list that reorders or loses rows while it is edited: found by its
/// identity, each control given its value and writing the change in its event.
struct RowEditingSample: SampleContent, ExampleContent {
    static let id = "rowEditing"
    static let title = "Editing a list's row"
    static let summary = "A row of a list kept as a value, each control writing its change by the row's identity."

    // The list is moved by a hand of its own, so the example is not put in a
    // scroller, and it takes the whole cell.
    static let scrolls = false
    static let fills = true

    // listing: RowEditingSample
    var body: some View {
        KeptChores()
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Choose a chore, then type in it or tick it: the counter moves, and the list shows the change.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A position in a list is a place, not a row - `$chores[1]` is whatever stands second. A row "
                + "edited while its list may reorder is given each control's value, and the control's event "
                + "writes the change into the row of that identity.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
