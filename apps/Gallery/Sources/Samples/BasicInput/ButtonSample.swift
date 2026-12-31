import StateUI

/// A button wired to a click, above an outlined one, a disabled one and one whose long words wrap.
struct ButtonSample: SampleContent, ExampleContent {
    // listing: ButtonSample
    @State private var counter = 0
    @State private var wraps = true
    // listing: end

    static let id = "button"
    static let title = "Button"
    static let summary = "A button and its click: with a picture, outlined, disabled and with words that wrap."

    // listing: ButtonSample
    var body: some View {
        VStack {
            // The count is read here, so a click builds this closure again.
            DebugInfoLabel()

            Button("Increment") { counter += 1 }
                .alignment(horizontal: .center)

            Text("Clicked \(counter) time(s)")
                .textAlignment(horizontal: .center)

            // Words with a picture: the button's label.
            Button {
                counter += 1
            } label: {
                Label("Add one", icon: .add)
            }
            .alignment(horizontal: .center)

            Button("Outlined") { counter += 1 }
                .background(.transparent)
                .textColor(Palette.accent)
                .stroke(Palette.accent)
                .lineWidth(1)
                .shape(.capsule)
                .padding(horizontal: 20, vertical: 10)
                .alignment(horizontal: .center)

            Button("Disabled") { counter += 1 }
                .isEnabled(false)
                .alignment(horizontal: .center)

            Toggle("Wrap the long words", isOn: $wraps).kind(.switch)
                .alignment(horizontal: .center)

            // Wrapped, the words stand on as many lines as the width leaves them; else they are cut short.
            Button("Words enough to stand on more than one line") { counter += 1 }
                .lineBreak(wraps ? .wordWrap : .tailTruncation)
                .width(180)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? { nil }
}
