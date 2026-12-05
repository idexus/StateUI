// listing: RecordEditingSample
import Observation
// listing: end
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

/// A model of the kind another package ships: nothing of StateUI in it.
@MainActor @Observable
private final class Player {
    var title = "Untitled"
    var progress = 0.4
}

/// The properties of a model: the same form, lent the model's properties as a
/// record's fields are lent. What the model writes itself arrives too.
private struct LentPlayer: View {
    @State private var player = Player()

    var body: some View {
        VStack {
            SectionTitle("A model of another package")
            DebugInfoLabel()

            DraftFields(title: $player.title, progress: $player.progress)

            // The model's own write, with nobody's binding in it: the slider is sent there.
            Button("The model plays on").onClicked { player.progress = player.progress < 0.9 ? 1 : 0.1 }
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
            Toggle($done).kind(.checkbox)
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

// listing: end

/// One record edited three ways: a value whose fields are lent to the controls,
/// a model of another package whose properties are, and a class whose fields
/// are states of their own.
struct RecordEditingSample: SampleContent, ExampleContent {
    static let id = "recordEditing"
    static let title = "Editing a record"
    static let summary = "The fields of a value, of another package's model and of a class of states, lent to controls."

    // listing: RecordEditingSample
    var body: some View {
        VStack {
            LentDraft()

            LentPlayer()

            LiveTodos()
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Type a title or drag a slider, start over, let the model play on: no counter moves. Type in a "
                + "todo: its counter stands too.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A record's field is lent as the record is - `$draft.title` - and a control writes it into the "
                + "record, which is written once and keeps its other fields. An `@Observable` model's property "
                + "is lent the same way, `$player.title`, and heard when the model writes it. A todo's fields "
                + "are states of their own, handed over as `todo.$title`.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
