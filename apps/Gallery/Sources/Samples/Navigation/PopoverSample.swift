import StateUI

/// A button's popover of filters, which Done or a tap beside it closes.
private struct MailFilters: ExampleContent {
    // listing: MailFilters
    @State private var filtering = false
    @State private var unreadOnly = false
    @State private var flaggedOnly = false

    var body: some View {
        VStack {
            Button("Filters") { filtering = true }
                .alignment(horizontal: .start)
                .popover(isPresented: $filtering) {
                    VStack {
                        Toggle("Unread only", isOn: $unreadOnly).kind(.switch)
                        Toggle("Flagged only", isOn: $flaggedOnly).kind(.switch)
                        Button("Done") { filtering = false }
                    }
                    .spacing(12)
                    .padding(16)
                }

            Text(filtering ? "The popover shows" : "The popover is closed")
                .font(.size(13))
                .textColor(Palette.accent)
        }
        .spacing(10)
        .alignment(horizontal: .start)
    }
    // listing: end

    var notes: (any View)? {
        Text("Open the filters, then close them with Done or by tapping beside them.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A popover of the explanation a state holds: another topic shows another in its place.
private struct Explanations: ExampleContent {
    // listing: Explanations
    @State private var explained: String?

    var body: some View {
        HStack {
            Button("Sync") { explained = "Sync keeps your mail the same on every device." }
            Button("Backup") { explained = "Backup saves a copy of your mail every night." }
        }
        .spacing(10)
        .alignment(horizontal: .start)
        .popover(item: $explained) { words in
            Text(words).width(220).padding(16)
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Tap a topic, then the other while its explanation shows.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// What a view shows in the platform's popover, by the view.
struct PopoverSample: SampleContent {
    static let id = "popover"
    static let title = "Popover"
    static let summary = "What a view shows over the page by itself, as long as a state says."

    var examples: [Example] {
        [Example(MailFilters()), Example(Explanations())]
    }
}
