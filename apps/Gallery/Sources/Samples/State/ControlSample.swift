import StateUI

/// A view keeps a handle for a control it shows, and calls the control through it.
struct ControlSample: SampleContent {
    static let id = "control"
    static let title = "A control's handle"
    static let summary = "Keep a handle in a state, pin it on a control, call the control through it."

    var examples: [Example] {
        [
            Example(SharedTextRows()), Example(RowsHandedTheirHandles()), Example(OneHandleTwoFields()),
            Example(FormKeepingItsHandle()),
        ]
    }
}

/// Rows showing one text, each with a field named as the others' and a handle of its own.
private struct SharedTextRows: ExampleContent {
    // listing: SharedTextRows
    /// The words every row's field shows.
    @State private var name = ""
    @State private var rows = [1, 2]
    @State private var says = "Edit a row, reverse the rows, edit it again."

    var body: some View {
        VStack {
            ForEach(rows) { row in
                SharedTextRow(row: row, name: $name, says: $says)
            }

            HStack {
                Button("Add a row")
                    .accessibilityIdentifier("control.add")
                    .onClicked { rows.append((rows.max() ?? 0) + 1) }
                Button("Reverse")
                    .accessibilityIdentifier("control.reverse")
                    .onClicked { rows.reverse() }
                Button("Remove the last")
                    .accessibilityIdentifier("control.remove")
                    .isEnabled(rows.count > 1)
                    .onClicked { rows.removeLast() }
            }
            .spacing(10)
            .wraps(true)

            Text(says)
                .accessibilityIdentifier("control.rows.says")
                .fontSize(13)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Every row's field shows the same words and is named `editor`, and each row keeps a handle of its "
            + "own: the text is shared, the handles are not. A row's button reaches its own row's field however "
            + "the rows stand, and a row that leaves takes its handle with it.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

// listing: SharedTextRows
/// One row: a field named `editor`, as every row's is, and the handle the row keeps for it.
private struct SharedTextRow: View {
    let row: Int
    @Binding var name: String
    @Binding var says: String
    @State private var editor = Control<TextField>()

    var body: some View {
        Grid {
            TextField($name)
                .accessibilityIdentifier("control.row.\(row)")
                .placeholder("Row \(row)")
                .id("editor")
                .control(editor)

            // The handle is the row's own, so the keyboard goes to this row's field.
            Button("Edit \(row)")
                .accessibilityIdentifier("control.edit.\(row)")
                .gridColumn(1)
                .onClicked(policy: .ignoreWhileRunning) {
                    says = try await editor.focus() ? "Row \(row) has the keyboard." : "Row \(row) declined it."
                }
        }
        .columns(.fill, .automatic)
        .columnSpacing(10)
    }
}
// listing: end

/// Rows handed the handles their page keeps, and the page's button and bar acting on the chosen row.
private struct RowsHandedTheirHandles: ExampleContent {
    // listing: RowsHandedTheirHandles
    /// The words every row's field shows.
    @State private var name = ""

    /// The rows as the page keeps them: each with the handle of its field.
    @State private var rows = [HandedRow.Kept(1), HandedRow.Kept(2)]
    @State private var chosen = 1
    @State private var says = "Choose a row, reverse the rows, edit from the bar."

    var body: some View {
        VStack {
            ForEach(rows, id: \.number) { row in
                HandedRow(row: row, name: $name, chosen: $chosen)
            }

            HStack {
                Button("Add a row")
                    .accessibilityIdentifier("control.handed.add")
                    .onClicked { rows.append(HandedRow.Kept((rows.map(\.number).max() ?? 0) + 1)) }
                Button("Reverse")
                    .accessibilityIdentifier("control.handed.reverse")
                    .onClicked { rows.reverse() }
                Button("Remove the last")
                    .accessibilityIdentifier("control.handed.remove")
                    .isEnabled(rows.count > 1)
                    .onClicked { rows.removeLast() }
            }
            .spacing(10)
            .wraps(true)

            Button("Edit the chosen row")
                .accessibilityIdentifier("control.handed.edit")
                .onClicked(policy: .ignoreWhileRunning) { await edit() }

            Text(says)
                .accessibilityIdentifier("control.handed.says")
                .fontSize(13)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
        .toolbar {
            // The bar is the page's, and so are the handles: its button reaches the chosen row's field.
            ToolbarButton("Edit")
                .accessibilityIdentifier("control.handed.bar")
                .onClicked(policy: .ignoreWhileRunning) { await edit() }
        }
    }

    /// Puts the keyboard on the chosen row's field, through the handle the page keeps for it.
    private func edit() async {
        guard let row = rows.first(where: { $0.number == chosen }) else {
            says = "Row \(chosen) left."
            return
        }
        do {
            says = try await row.editor.focus() ? "Row \(chosen) has the keyboard." : "Row \(chosen) declined it."
        } catch {
            says = "\(error)"
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("The page keeps the handles and hands each row its own, so the page's button and the bar's reach the "
            + "chosen row's field wherever the row stands. A row holds nothing that changes as the page says what "
            + "happened, so it is carried - and its field keeps its handle.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

// listing: RowsHandedTheirHandles
/// One row: handed the handle its page keeps for it, which it pins on its field.
private struct HandedRow: View {
    /// A row as its page keeps it: its number and the handle of its field.
    struct Kept {
        let number: Int
        let editor = Control<TextField>()

        init(_ number: Int) { self.number = number }
    }

    let row: Kept
    @Binding var name: String
    @Binding var chosen: Int

    var body: some View {
        Grid {
            TextField($name)
                .accessibilityIdentifier("control.handed.row.\(row.number)")
                .placeholder("Row \(row.number)")
                .id("editor")
                .control(row.editor)

            Button(chosen == row.number ? "Chosen" : "Choose \(row.number)")
                .accessibilityIdentifier("control.handed.choose.\(row.number)")
                .gridColumn(1)
                .onClicked { chosen = row.number }
        }
        .columns(.fill, .automatic)
        .columnSpacing(10)
    }
}
// listing: end

/// One handle that two fields may wear at once, which a call through it refuses.
private struct OneHandleTwoFields: ExampleContent {
    // listing: OneHandleTwoFields
    @State private var showsFirst = true
    @State private var showsSecond = false
    @State private var text = ""
    @State private var says = "Show one field, both or none, and focus."

    /// One handle, pinned on whichever of the two fields is shown.
    @State private var editor = Control<TextField>()

    var body: some View {
        VStack {
            Toggle("The first field", isOn: $showsFirst).kind(.switch)
                .accessibilityIdentifier("control.first.shown")
            Toggle("The second field", isOn: $showsSecond).kind(.switch)
                .accessibilityIdentifier("control.second.shown")

            if showsFirst {
                TextField($text)
                    .accessibilityIdentifier("control.first")
                    .placeholder("The first field")
                    .id("first")
                    .control(editor)
            }
            if showsSecond {
                TextField($text)
                    .accessibilityIdentifier("control.second")
                    .placeholder("The second field")
                    .id("second")
                    .control(editor)
            }

            // On one field the call is performed; on none or on both it throws before anything is sent.
            Button("Focus")
                .accessibilityIdentifier("control.focus")
                .onClicked(policy: .ignoreWhileRunning) {
                    do {
                        says = try await editor.focus() ? "Focused." : "Declined."
                    } catch {
                        says = "\(error)"
                    }
                }

            Text(says)
                .accessibilityIdentifier("control.fields.says")
                .fontSize(13)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("A handle is for one control. With one field shown, Focus puts the keyboard on it. With none, the "
            + "call says the handle is on no view; with both, that it is on several - both fields stay as they "
            + "are, and with one of them hidden again the other answers.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

/// A model that keeps the handle of the field showing its words.
private struct FormKeepingItsHandle: ExampleContent {
    // listing: FormKeepingItsHandle
    @State private var form = SearchForm()
    @State private var shown = true
    @State private var says = "Begin editing, hide the field, begin again."

    var body: some View {
        VStack {
            Toggle("Show the field", isOn: $shown).kind(.switch)
                .accessibilityIdentifier("control.form.shown")

            if shown {
                TextField(form.$query)
                    .accessibilityIdentifier("control.form.field")
                    .placeholder("Search")
                    .control(form.queryField)
            }

            // The model calls through the handle it keeps; the view only pins it.
            Button("Begin editing")
                .accessibilityIdentifier("control.form.begin")
                .onClicked(policy: .ignoreWhileRunning) {
                    do {
                        says = try await form.beginEditing() ? "The form's field has the keyboard." : "Declined."
                    } catch {
                        says = "\(error)"
                    }
                }

            Text(says)
                .accessibilityIdentifier("control.form.says")
                .fontSize(13)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("The form keeps its words and the handle of the field that shows them. The view pins the handle; "
            + "the form begins editing by itself. With the field hidden the handle is on no view, and the call "
            + "says so.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

// listing: FormKeepingItsHandle
/// A form: its words, and the handle of the field showing them.
@MainActor
private final class SearchForm {
    @State var query = ""
    @State private var editor = Control<TextField>()

    /// The handle the form's view pins on its field.
    var queryField: Control<TextField> { editor }

    func beginEditing() async throws -> Bool {
        try await editor.focus()
    }
}
// listing: end
