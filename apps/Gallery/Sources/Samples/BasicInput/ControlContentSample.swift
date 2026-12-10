import StateUI

/// Controls showing views of their own in place of their words: a button, one part following its press; a menu's
/// button showing what was chosen from it; a toggle, one part following its value; a link opening its address.
struct ControlContentSample: SampleContent, ExampleContent {
    // listing: ControlContentSample
    @State private var opened = 0
    @State private var sorting = "Name"
    @State private var notifications = true
    // listing: end

    static let id = "controlContent"
    static let title = "Control content"
    static let summary = "Controls showing views of your own in place of their words, a part of them following the control."

    // listing: ControlContentSample
    var body: some View {
        VStack {
            Text("Press the row and hold: its arrow dims while the press stands.")
                .font(.size(14))

            // One control: its words name it to a screen reader, and a press on its content is its own.
            Button("My account", action: open)
                .accessibilityIdentifier("content.row")
                .content {
                    HStack {
                        VStack {
                            Text("My account")
                            Text("Manage your profile")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)

                        Spacer()

                        // A part's look while the button holding it is pressed: no content is made again.
                        Image(.forward)
                            .controlState(.pressed, of: Button.self) { $0.opacity(0.3) }
                    }
                    .spacing(12)
                }

            Text("Opened \(opened) times")
                .font(.size(13))
                .textColor(Palette.accent)

            Text("Choose a sorting: the row shows it.")
                .font(.size(14))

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

            Text("Turn the setting: its detail dims while it is off.")
                .font(.size(14))

            // A toggle shows content where its words stand, its switch or its box beside it.
            Toggle("Notifications", isOn: $notifications)
                .accessibilityIdentifier("content.setting")
                .content {
                    VStack {
                        Text("Notifications")
                        Text("Sound and badge")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .controlState(.off, of: Toggle.self) { $0.opacity(0.4) }
                    }
                    .spacing(2)
                }

            // A link shows content too: its address and its one opening stay its own, its words name it.
            Link("StateUI's documentation", address: "https://stateui.dev/docs")
                .accessibilityIdentifier("content.link")
                .content {
                    HStack {
                        Image(.link)
                        VStack {
                            Text("Documentation")
                                .textColor(Palette.accent)
                            Text("stateui.dev")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)
                    }
                    .spacing(8)
                }
        }
        .spacing(16)
    }

    private func open() {
        opened += 1
    }
    // listing: end

    var notes: (any View)? {
        Text("The control keeps its frame, its focus and its name - the words of its initializer. Content holds "
            + "passive views; in a menu and on a bar the control shows its words and its icon. A menu's button "
            + "keeps its menu and its arrow; a toggle its switch or its box, a tap on its content doing what a tap "
            + "on its words does; a link its address, opened once.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
