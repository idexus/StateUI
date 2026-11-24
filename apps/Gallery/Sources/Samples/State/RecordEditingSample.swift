import StateUI

// listing: RecordEditingSample
/// A record kept as a value.
private struct Draft {
    var title = "Untitled"
    var progress = 0.4
}

/// A form that borrows two fields, whoever's they are.
private struct DraftFields: View {
    @Binding var title: String
    @Binding var progress: Double

    var body: some View {
        VStack {
            TextField($title)
                .accessibilityLabel("Title")
            Slider($progress)
                .accessibilityLabel("Progress")
            // A second view of the same field: it fades as the thumb moves.
            Rectangle()
                .fill(Palette.brand)
                .height(6)
                .opacity($progress)
        }
        .spacing(8)
    }
}

/// The fields of a value: each control is lent one field of the record and
/// writes it there, and nothing here is built again.
private struct LentDraft: View {
    @State private var draft = Draft()

    var body: some View {
        VStack {
            SectionTitle("A value and its fields")
            DebugInfoLabel()

            DraftFields(title: $draft.title, progress: $draft.progress)

            // The whole record written at once: both controls follow.
            Button("Start over").onClicked { draft = Draft() }
        }
        .spacing(8)
    }
}

/// A row edited live: each field a state of its own, which the host carries.
@MainActor
private final class Todo {
    let id: Int
    @State var title: String
    @State var done = false

    init(id: Int, title: String) {
        self.id = id
        // The state made here: a wrapped property is not assigned in `init`.
        _title = State(wrappedValue: title)
    }
}

/// A row that borrows its fields whole.
private struct TodoRow: View {
    @Binding var title: String
    @Binding var done: Bool

    var body: some View {
        // The field takes what the check box leaves.
        Grid {
            CheckBox($done)
                .accessibilityLabel("Done")
            TextField($title)
                .accessibilityLabel("Todo")
                .gridColumn(1)
        }
        .columns(.automatic, .fill)
        .columnSpacing(8)
    }
}

/// The rows of a class of states: typing writes that row's own state, and
/// nothing here is built again.
private struct LiveTodos: View {
    @State private var todos = [Todo(id: 1, title: "Milk"), Todo(id: 2, title: "Bread")]

    var body: some View {
        VStack {
            SectionTitle("A class of states")
            DebugInfoLabel()

            ForEach(todos, id: \.id) { todo in
                TodoRow(title: todo.$title, done: todo.$done)
            }
        }
        .spacing(8)
    }
}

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
    @State private var chosen: Int? = 1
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
            .selection($chosen)
            .isRefreshing($refreshing)
            .onRefreshRequested(policy: .ignoreWhileRunning) {
                defer { refreshing = false }
                try await Task.sleep(for: .seconds(1))
            }
            .gridRow(1)

            VStack {
                if let chore = chores.first(where: { $0.id == chosen }) {
                    TextField(chore.title)
                        .accessibilityLabel("Chore")
                        .onTextChanged { title in edit(chore.id) { $0.title = title } }

                    CheckBox("Done", isOn: chore.done)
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

/// One record edited three ways: a value whose fields are lent to the controls,
/// a class whose fields are states, and a list's row written from each
/// control's event.
struct RecordEditingSample: SampleContent, ExampleContent {
    static let id = "recordEditing"
    static let title = "Editing a record"
    static let summary = "A record's fields lent to controls, a class of states, and a list's row written from an event."

    // The list is moved by a hand of its own, so the example is not put in a
    // scroller, and it takes the whole cell.
    static let scrolls = false
    static let fills = true

    // listing: RecordEditingSample
    var body: some View {
        Grid {
            LentDraft()
                .gridRow(0)

            LiveTodos()
                .gridRow(1)

            KeptChores()
                .gridRow(2)
        }
        .rows(.automatic, .automatic, .fill)
        .rowSpacing(16)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Type a title or drag the slider, then start over: the first counter stands. Type in a todo: "
                + "its counter stands. Type in a chore or choose another: its counter moves.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A record's field is lent as the record is - `$draft.title` - and a control writes it into the "
                + "record. A todo's fields are states of its own. A chore is a row of a list: each control is "
                + "given its value, and its event writes the change by the chore's identity.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
