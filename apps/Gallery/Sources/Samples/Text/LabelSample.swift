import StateUI

/// Words with a picture beside them: on their own, read from a state, as a sidebar's rows, and with the picture on each side.
struct LabelSample: SampleContent {
    static let id = "label"
    static let title = "Label"
    static let summary = "Words with a picture on any side of them, nobody choosing them: alone and as a sidebar's rows."

    var examples: [Example] {
        [Example(LabelStates()), Example(LabelSides())]
    }
}

/// Labels on their own, one read from a state, and a sidebar's rows.
struct LabelStates: ExampleContent {
    // listing: LabelStates
    /// What the status line says, and whether the rows' pictures stand larger.
    @State private var status = "Synced"
    @State private var large = false

    var body: some View {
        VStack {
            Label("Home", icon: .home)
            Label("Favorites", icon: .star).textColor(.orange).font(.weight(.semibold))

            // Words from a state: the label shows each new text, and nothing is built again.
            HStack {
                Label($status, icon: .refresh)
                Button("Sync") { status = status == "Synced" ? "Syncing…" : "Synced" }
            }
            .spacing(12)

            // A sidebar's rows: every picture in one square, as far from its words.
            VStack {
                Label("Inbox", icon: .mail).iconSize(large ? 28 : 20).iconSpacing(12)
                Label("Calendar", icon: .calendar).iconSize(large ? 28 : 20).iconSpacing(12)
                Label("Gallery", icon: "nav_home.png")
                    .iconSize(large ? 28 : 20).iconSpacing(12)
            }
            .spacing(10)

            Toggle("Larger pictures", isOn: $large).kind(.switch)
        }
        .spacing(12)
        // On the page's bar: words nobody chooses, in their color where the bar draws one.
        .toolbar { Label("Favorites", icon: .star).textColor(.orange) }
    }
    // listing: end

    var notes: (any View)? {
        Text("Press Sync to change the status line's words; turn on Larger pictures to resize the rows' pictures. "
            + "The bar's Favorites wears its color where the platform's bar draws words in one.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A picture on each side of its words.
struct LabelSides: ExampleContent {
    // listing: LabelSides
    @State private var side = IconSide.automatic
    @State private var pictured = true

    var body: some View {
        VStack {
            HStack {
                Label("Start", icon: .star).iconSide(.start)
                Label("End", icon: .star).iconSide(.end)
                Label("Top", icon: .star).iconSide(.top)
                Label("Bottom", icon: .star).iconSide(.bottom)
            }
            .spacing(24)

            // The side from a state: the picture and the words change
            // places, and neither is made again. With no picture the words
            // stand alone, no room kept for one.
            Label("Photos", icon: pictured ? "nav_media.png" : nil)
                .iconSide($side)
                .iconSize(32)
                .font(.size(17))
                .alignment(horizontal: .center)
                .accessibilityIdentifier("label.sided")

            Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                .accessibilityLabel("Picture's side")
                .accessibilityIdentifier("label.side")

            SwitchRow("With its picture", $pictured)
        }
        .spacing(20)
    }
    // listing: end

    var notes: (any View)? {
        Text("Choose where the picture stands. `Automatic` leaves it to the place showing the label: before the words on a page, "
            + "and in a `Picker` where the platform's control puts one.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
