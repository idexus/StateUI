import StateUI

/// Controls showing views of their own in place of their words: a button, one part following its press; a button
/// with a menu beside it, showing what was chosen; a toggle, one part following its value; a link opening its
/// address.
struct ControlContentSample: SampleContent, ExampleContent {
    // listing: ControlContentSample
    @State private var opened = 0
    @State private var sorting = "Sorted by name"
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

            // One control: its words name it to a screen reader, and its content takes them as `face.text`. A press on
            // its content is its own.
            Button("My account", action: open) { face in
                HStack {
                    VStack {
                        face.text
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
            .accessibilityIdentifier("content.row")

            Text("Opened \(opened) times")
                .font(.size(13))
                .textColor(Palette.accent)

            Text("Choose a sorting: the row says it. Its click takes the next one, its arrow opens them all.")
                .font(.size(14))

            // Words carried from a state: `face.text` follows the state as the button's name does, with no content
            // made again. A button with a menu beside it shows content the same way: its click is its own, its
            // arrow opens the menu.
            Button($sorting, action: sortNext) { face in
                HStack {
                    Image(.menu)
                    face.text
                    Spacer()
                }
                .spacing(12)
            }
            .menu {
                Button("Name") { sorting = "Sorted by name" }
                Button("Date") { sorting = "Sorted by date" }
            }
            .accessibilityIdentifier("content.sort")

            Text("Turn the setting: its detail dims while it is off.")
                .font(.size(14))

            // A toggle shows content where its words stand, its switch or its box beside it.
            Toggle("Notifications", isOn: $notifications) { face in
                VStack {
                    face.text
                    Text("Sound and badge")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                        .controlState(.off, of: Toggle.self) { $0.opacity(0.4) }
                }
                .spacing(2)
            }
            .accessibilityIdentifier("content.setting")

            // A link shows content too: its address and its one opening stay its own, its words name it. A content
            // showing none of its control's face takes it unnamed.
            Link("StateUI's documentation", address: "https://stateui.dev/docs") { _ in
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
            .accessibilityIdentifier("content.link")
        }
        .spacing(16)
    }

    private func open() {
        opened += 1
    }

    private func sortNext() {
        sorting = sorting == "Sorted by name" ? "Sorted by date" : "Sorted by name"
    }
    // listing: end

    var notes: (any View)? {
        Text("The control keeps its frame, its focus and its name - the words of its initializer, which its content "
            + "takes as face.text. Content holds "
            + "passive views; in a menu and on a bar the control shows its words and its icon. A button with a "
            + "menu keeps its menu and its arrow; a toggle its switch or its box, a tap on its content doing what "
            + "a tap on its words does; a link its address, opened once.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
