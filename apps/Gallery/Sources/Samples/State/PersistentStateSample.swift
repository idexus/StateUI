import StateUI

// listing: PersistentStateSample
/// How dark the gallery's own demonstration paints - kept as the text it is
/// spelled with, which is what makes conformance one line.
enum Shade: String, PersistentValue {
    case quiet
    case bold
}
// listing: end

// listing: PersistentStateSample
extension PersistentKey where Value == Int {
    /// How many times the user has pressed the button, ever.
    static let visits = PersistentKey("dev.stateui.gallery.visits")
}

extension PersistentKey where Value == String {
    /// What the user is called.
    static let who = PersistentKey("dev.stateui.gallery.who")

    /// A note of several lines, kept letter for letter.
    static let note = PersistentKey("dev.stateui.gallery.note")
}

extension PersistentKey where Value == Shade {
    /// Whether the panel below paints loudly.
    static let shade = PersistentKey("dev.stateui.gallery.shade")
}
// listing: end

/// `@State` under a key is state the application KEEPS - the value is there
/// again the next time the app opens, with nothing to load and nothing to save.
struct PersistentStateSample: SampleContent, ExampleContent {
    // listing: PersistentStateSample
    @State(persistentKey: .visits) private var visits = 0
    @State(persistentKey: .who) private var who = ""
    @State(persistentKey: .shade) private var shade = Shade.quiet
    @State(persistentKey: .note) private var note = ""
    // listing: end

    static let id = "persistent-state"
    static let title = "Persistent state"
    static let summary = "State under a key survives the app being closed."

    static var code: String { Listings.joined("PersistentStateSample") }

    var notes: (any View)? {
        VStack {
            Text("Close the app completely and open it again: the count, the name and "
                + "the note are where you left them - the note's lines, its accent laid "
                + "over a letter and its family of three joined into one picture as well.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The value written beside the state - `= 0` - is what it holds when "
                + "the store has nothing under that name, so the default stays where "
                + "it can be seen. Reading and writing are exactly what they are on any "
                + "other @State: nothing is awaited, and a write reaches the store by "
                + "itself.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("They are kept in the platform's own settings store where it has one - "
                + "UserDefaults, SharedPreferences - beside whatever else the app keeps "
                + "there, and in a file of the host's where it has none. So a key holds "
                + "only what such a store holds: a whole number, a number, true or false, "
                + "or text. An enum over one of those is one line, as Shade is here.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: PersistentStateSample
    var body: some View {
        VStack {
            // Every one of the three kept values is read here, so this is what
            // a write rebuilds - and the reading names which one it was for.
            DebugInfoLabel()

            Text("Pressed \(visits) times, ever")
                .fontSize(22)
                .horizontalTextAlignment(.center)

            HStack {
                Button("Press")
                    .onClicked { visits += 1 }

                Button("Start over")
                    .isEnabled(visits != 0)
                    .onClicked { visits = 0 }
            }
            .spacing(12)
            .horizontalAlignment(.center)

            TextField($who)
                .accessibilityIdentifier("persistent-state.who")
                .accessibilityLabel("Your name")
                .placeholder("Your name")

            Text(who.isEmpty ? "Welcome back" : "Welcome back, \(who)")
                .fontSize(17)
                .horizontalTextAlignment(.center)

            // A key whose value is an enum - kept as the word it is spelled
            // with, so anything else that opens the store can read it.
            Toggle("Bold shade", isOn: shade == .bold).kind(.switch)
                .onToggled { on in shade = on ? .bold : .quiet }

            Rectangle()
                .fill(shade == .bold ? Palette.accent : Palette.well)
                .height(48)
                .cornerRadius(8)

            // Lines, an accent laid over its letter and a family joined into
            // one picture come back as they were written.
            TextEditor($note)
                .accessibilityIdentifier("persistent-state.note")
                .accessibilityLabel("A note")
                .placeholder("A note of several lines")
                .height(88)

            Button("Write lines with marks")
                .horizontalAlignment(.center)
                .onClicked { note = "Cafe\u{301} at noon,\nthe family 👨\u{200D}👩\u{200D}👧 too." }
        }
        .spacing(14)
    }
    // listing: end
}
