import StateUI

/// Words with a picture before them: on their own, read from a state, and as a sidebar's rows.
struct LabelSample: SampleContent, ExampleContent {
    static let id = "label"
    static let title = "Label"
    static let summary = "Words with a picture before them, nobody choosing them: on their own and as a sidebar's rows."

    // listing: LabelSample
    /// What the status line says, and whether the rows' pictures stand larger.
    @State private var status = "Synced"
    @State private var large = false

    var body: some View {
        VStack {
            Label("Home", icon: .platform(.home))
            Label("Favorites", icon: .platform(.star)).textColor(.orange).fontWeight(.semibold)

            // Words from a state: the label shows each new text, and nothing is built again.
            HStack {
                Label($status, icon: .platform(.refresh))
                Button("Sync") { status = status == "Synced" ? "Syncing…" : "Synced" }
            }
            .spacing(12)

            // A sidebar's rows: every picture in one square, as far from its words.
            VStack {
                Label("Inbox", icon: .platform(.mail)).iconSize(large ? 28 : 20).iconSpacing(12)
                Label("Calendar", icon: .platform(.calendar)).iconSize(large ? 28 : 20).iconSpacing(12)
                Label("Gallery", icon: ImageSource(light: "nav_home.png", dark: "nav_home_dark.png"))
                    .iconSize(large ? 28 : 20).iconSpacing(12)
            }
            .spacing(10)

            Toggle("Larger pictures", isOn: $large).kind(.switch)
        }
        .spacing(12)
        // On the page's bar: words nobody chooses, in their color where the bar draws one.
        .toolbar { Label("Favorites", icon: .platform(.star)).textColor(.orange) }
    }
    // listing: end

    var notes: (any View)? {
        Text("Press Sync to change the status line's words; turn on Larger pictures to resize the rows' pictures. "
            + "The bar's Favorites wears its color where the platform's bar draws words in one.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
