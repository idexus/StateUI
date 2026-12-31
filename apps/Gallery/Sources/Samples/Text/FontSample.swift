import StateUI

/// A font as one value: the platform's type ramp from display to caption, the four weights, the platform's own two
/// families, and digits of one width.
struct FontSample: SampleContent, ExampleContent {
    static let id = "font"
    static let title = "Font"
    static let summary = "One value for the platform's type ramp, its own two families, a weight and digits of one width."

    // listing: FontSample
    /// A font kept as a value and handed to a text and a field alike.
    static let code = Font.monospaced.size(13)

    /// The words a field edits in that font.
    @State private var source = "let total = 3"

    /// The step a line stands at, moved by the buttons and handed to the line as a state.
    @State private var role = TextRole.title

    /// The seconds a countdown has left, and whether its digits are all as wide.
    @State private var seconds = 20
    @State private var monospaced = true

    var body: some View {
        VStack {
            Text("Display").font(.display)
            Text("Title").font(.title)
            Text("Subtitle").font(.subtitle)
            Text("Headline").font(.headline)
            Text("Body").font(.body)
            Text("Caption").font(.caption)

            HStack {
                Text("Regular").font(.weight(.regular))
                Text("Medium").font(.weight(.medium))
                Text("Semibold").font(.weight(.semibold))
                Text("Bold").font(.weight(.bold))
            }
            .spacing(16)

            Text("A title, at a weight of its own").font(.title.weight(.regular))

            // One font for both; each platform answers `.monospaced` with its own font of letters one width.
            Text("iiii WWWW").font(Self.code)
            TextField($source).font(Self.code)

            // A run says the platform's own font again inside a text set in letters of one width.
            Text {
                TextSpan("Letters of one width, ")
                TextSpan("and the platform's own.").font(.system)
            }
            .font(.monospaced)

            Text("Stepped through the ramp").font(role: $role)

            HStack {
                Button("Larger") { role = TextRole(rawValue: role.rawValue - 1) ?? .display }
                Button("Smaller") { role = TextRole(rawValue: role.rawValue + 1) ?? .caption }
            }
            .spacing(8)

            // With digits of their own width, the words after the number move as it counts.
            HStack {
                Text("\(seconds) s left").font(.attributes(monospaced ? .monospacedDigits : []))
                Button("Count down", policy: .cancelPrevious) {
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
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
