import StateUI

/// A day picked from a calendar: a binding, and the event that answers a pick.
struct DatePickerSample: SampleContent, ExampleContent {
    // listing: DatePickerSample
    @State private var due = LocalDate(year: 2026, month: 8, day: 2)
    @State private var chosen = ""
    @State private var picks = 0
    // listing: end

    static let id = "datePicker"
    static let title = "DatePicker"
    static let summary = "A day chosen from a calendar, in no time zone."

    // listing: DatePickerSample
    var body: some View {
        VStack {
            // `due` is printed below, so picking a day builds this closure; the
            // picker itself is handed the state.
            DebugInfoLabel()

            DatePicker($due)
                .accessibilityIdentifier("datePicker.due")
                .accessibilityLabel("Due date")
                .minimum(LocalDate(year: 2020, month: 1, day: 1))
                .maximum(LocalDate(year: 2030, month: 12, day: 31))
                .format(.long)
                .onDateChanged { date in
                    chosen = date.text
                    picks += 1
                }

            Text("Due \(due.text)")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            Text(picks == 0
                ? "onDateChanged has not fired"
                : "onDateChanged: \(chosen), \(picks) so far")
                .font(.size(13))
                .textAlignment(horizontal: .center)

            // A day written from the TREE is not a pick: the field moves and
            // the count stays where it is.
            Button("Push it to New Year") { due = LocalDate(year: 2027, month: 1, day: 1) }
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The binding and the event are two halves of one choice: `$due` takes "
                + "the chosen day into state, and `onDateChanged` runs after that write "
                + "with the same day - which is where anything beyond holding the value "
                + "belongs. The button writes `due` from the tree instead, and the count "
                + "stays put: the event answers the USER picking a day and nothing "
                + "else.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A LocalDate is a day and no moment: it stays the same wherever the device goes. "
                + "A meeting everybody joins at once is a Date, and has its own page here: "
                + "One moment, two pickers.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The text in the field is the host's to write, in the user's locale; "
                + "`.format(.long)` asks for the long form.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
