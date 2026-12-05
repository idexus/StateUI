import StateUI

/// An on/off setting in each of its forms - the platform's own, a switch, a check box - reporting each flip as the
/// value it now has.
struct ToggleSample: SampleContent, ExampleContent {
    // listing: ToggleSample
    @State private var soundOn = true
    @State private var form = ToggleKind.automatic
    @State private var said = "not flipped yet"

    static let forms: [ToggleKind] = [.automatic, .switch, .checkbox]
    // listing: end

    static let id = "toggle"
    static let title = "Toggle"
    static let summary = "An on/off setting with the words it says beside it: the platform's own control, a switch "
        + "or a check box."

    // listing: ToggleSample
    var body: some View {
        VStack {
            // The flag is read here, so every flip builds this closure.
            DebugInfoLabel()

            Toggle("Sound", isOn: $soundOn)
                // Another form is another control, made anew on the same
                // state and words.
                .kind(form)
                .accessibilityIdentifier("toggle.sound")
                .tint(Palette.accent)
                // Runs after the binding's write-back, carrying what the
                // toggle NOW is.
                .onToggled { on in said = on ? "flipped on" : "flipped off" }

            Picker(Self.forms, selection: $form) { "\($0)".titled }
                .accessibilityIdentifier("toggle.form")
                .accessibilityLabel("Form")
                .kind(.segmented)

            Text(soundOn ? "on" : "off")
                .fontSize(15)
                .horizontalTextAlignment(.center)

            Text(said)
                .fontSize(12)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Automatic is the form this platform gives a setting. Tap the words: they belong to the toggle, so "
            + "they flip it, and a screen reader calls it by them.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
