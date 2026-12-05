import StateUI

/// The platform's type ramp, from display to caption, the four weights, and digits of one width.
struct TextRoleSample: SampleContent, ExampleContent {
    static let id = "text-role"
    static let title = "Text role"
    static let summary = "The platform's own sizes for a title, a body and a caption, four weights, and digits of one width."

    // listing: TextRoleSample
    /// The step a line stands at, moved by the buttons and handed to the line as a state.
    @State private var role = TextRole.title

    /// The seconds a countdown has left, and whether its digits are all as wide.
    @State private var seconds = 20
    @State private var monospaced = true

    var body: some View {
        VStack {
            Text("Display").textRole(.display)
            Text("Title").textRole(.title)
            Text("Subtitle").textRole(.subtitle)
            Text("Headline").textRole(.headline)
            Text("Body").textRole(.body)
            Text("Caption").textRole(.caption)

            HStack {
                Text("Regular").fontWeight(.regular)
                Text("Medium").fontWeight(.medium)
                Text("Semibold").fontWeight(.semibold)
                Text("Bold").fontWeight(.bold)
            }
            .spacing(16)

            Text("A title, at a weight of its own").textRole(.title).fontWeight(.regular)

            Text("Stepped through the ramp").textRole($role)

            HStack {
                Button("Larger").onClicked { role = TextRole(rawValue: role.rawValue - 1) ?? .display }
                Button("Smaller").onClicked { role = TextRole(rawValue: role.rawValue + 1) ?? .caption }
            }
            .spacing(8)

            // With digits of their own width, the words after the number move as it counts.
            HStack {
                Text("\(seconds) s left").fontAttributes(monospaced ? .monospacedDigits : [])
                Button("Count down").onClicked(policy: .cancelPrevious) {
                    seconds = 20
                    while seconds > 0 {
                        try await Task.sleep(for: .milliseconds(300))
                        seconds -= 1
                    }
                }
            }
            .spacing(12)

            Toggle("Digits of one width", isOn: $monospaced).kind(.switch)
        }
        .spacing(8)
    }
    // listing: end

    var notes: (any View)? {
        Text("Press Larger or Smaller to move a line through the ramp; count down with and without digits of one width.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
