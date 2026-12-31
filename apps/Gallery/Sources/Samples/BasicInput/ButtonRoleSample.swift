import StateUI

/// Buttons standing for the window's main action, its way out and an action that destroys something.
struct ButtonRoleSample: SampleContent, ExampleContent {
    // listing: ButtonRoleSample
    @State private var name = ""
    @State private var last = "nothing yet"
    @State private var platformStyle = false
    @State private var saveIsMain = true
    // listing: end

    static let id = "buttonRole"
    static let title = "Button role"
    static let summary = "The window's main action, its way out and a destructive one, each looking its role."

    // listing: ButtonRoleSample
    var body: some View {
        // The gallery's style for each role, or the platform's own.
        let style: StyleKey<Button>? = platformStyle ? .platform : nil

        return VStack {
            Text("Press Return or Escape; in the field, Return ends the name instead.")
                .font(.size(14))

            TextField($name)
                .placeholder("Name")
                .onSubmitted { last = "the name \(name)" }

            HStack {
                // Marked as an action that destroys something.
                Button("Delete") { last = "Delete" }
                    .style(style)
                    .role(.destructive)

                // Escape presses the way out.
                Button("Cancel") { last = "Cancel" }
                    .style(style)
                    .role(.cancel)

                // Return presses the main action; an ordinary button has no key.
                Button("Save") { last = "Save" }
                    .style(style)
                    .role(saveIsMain ? .primary : .normal)
            }
            .spacing(12)
            .wraps(true)

            Toggle("Save is the main action", isOn: $saveIsMain).kind(.switch)

            Toggle("Platform style", isOn: $platformStyle).kind(.switch)

            Text("Last: \(last)")
                .font(.size(13))
                .textColor(Palette.accent)
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("A shortcut the button states takes the place of its role's key. The gallery styles each role over "
            + "its every button's style; Platform style shows the platform's own, and where it has none for a "
            + "role, the button keeps its plain one.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
