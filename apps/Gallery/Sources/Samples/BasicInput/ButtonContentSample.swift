import StateUI

/// A button showing views of its own in place of its words, one of them following the button's press - and a
/// menu's button showing what was chosen from it.
struct ButtonContentSample: SampleContent, ExampleContent {
    // listing: ButtonContentSample
    @State private var opened = 0
    @State private var sorting = "Name"
    // listing: end

    static let id = "buttonContent"
    static let title = "Button content"
    static let summary = "A button showing views of your own in place of its words, a part of them following its press."

    // listing: ButtonContentSample
    var body: some View {
        VStack {
            Text("Press the row and hold: its arrow dims while the press stands.")
                .fontSize(14)

            // One control: its words name it to a screen reader, and a press on its content is its own.
            Button("My account", action: open)
                .accessibilityIdentifier("content.row")
                .content {
                    HStack {
                        VStack {
                            Text("My account")
                            Text("Manage your profile")
                                .fontSize(12)
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)

                        Spacer()

                        // A part's look while the button holding it is pressed: no content is made again.
                        Image(.platform(.forward))
                            .controlState(.pressed, of: Button.self) { $0.opacity(0.3) }
                    }
                    .spacing(12)
                }

            Text("Opened \(opened) times")
                .fontSize(13)
                .textColor(Palette.accent)

            Text("Choose a sorting: the row shows it.")
                .fontSize(14)

            // A menu's button shows content the same way: its click opens the menu, its arrow stands beside the
            // content, and a screen reader hears "Sort" with the value the row shows.
            Menu("Sort") {
                Button("Name") { sorting = "Name" }
                Button("Date") { sorting = "Date" }
            }
            .accessibilityIdentifier("content.sort")
            .accessibilityValue($sorting)
            .content {
                HStack {
                    Text("Sort")
                    Spacer()
                    Text($sorting)
                        .textColor(Palette.subtle)
                }
                .spacing(12)
            }
        }
        .spacing(16)
    }

    private func open() {
        opened += 1
    }
    // listing: end

    var notes: (any View)? {
        Text("The button keeps its frame, its focus and its name - the words of its initializer. Content holds "
            + "passive views; in a menu and on a bar the button shows its words and its icon. A menu's button "
            + "keeps its menu and its arrow.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
