import StateUI

/// An on/off setting in each of its forms - the platform's own, a switch, a check box, a button - reporting each flip
/// as the value it now has; buttons showing their pictures; and several check boxes at once.
struct ToggleSample: SampleContent, ExampleContent {
    // listing: ToggleSample
    @State private var soundOn = true
    @State private var showsWords = true
    @State private var boldWords = false
    @State private var form = ToggleKind.automatic
    @State private var alignment = Alignment.fill
    @State private var said = "not flipped yet"
    @State private var extras = [false, false, false]
    @State private var locked = false
    @State private var playing = false
    @State private var pinned = false
    @State private var fillsWhileOn = false

    static let forms: [ToggleKind] = [.automatic, .switch, .checkbox, .button]
    static let alignments: [Alignment] = [.fill, .start, .center, .end]
    // listing: end

    static let id = "toggle"
    static let title = "Toggle"
    static let summary = "An on/off setting: the platform's own control, a switch, a check box or a button that "
        + "stays pressed."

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
                // The keys turn it as a click does, whatever turned it last.
                .keyboardShortcut("l", modifiers: [.primary, .shift])
                // Its control alone, its words out of sight still naming it.
                .shows(showsWords ? .automatic : .iconOnly)
                // Its words take a text's look in every form.
                .fontWeight(boldWords ? .semibold : .regular)
                // Runs after the binding's write-back, carrying what the
                // toggle NOW is.
                .onToggled { on in said = on ? "flipped on" : "flipped off" }
                // Filling its row, a switch's words stand at the start and
                // the switch at the end; aligned, it is as wide as the two.
                .horizontalAlignment($alignment)

            Toggle("Words beside it", isOn: $showsWords)
                .accessibilityIdentifier("toggle.words")

            Toggle("Bold words", isOn: $boldWords)
                .accessibilityIdentifier("toggle.bold")

            Picker(Self.forms, selection: $form) { "\($0)".titled }
                .accessibilityIdentifier("toggle.form")
                .accessibilityLabel("Form")
                .kind(.segmented)

            Picker(Self.alignments, selection: $alignment) { "\($0)".titled }
                .accessibilityIdentifier("toggle.alignment")
                .accessibilityLabel("Alignment")
                .kind(.segmented)

            Text(soundOn ? "on" : "off")
                .fontSize(15)
                .horizontalTextAlignment(.center)

            Text(said)
                .fontSize(12)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)

            SectionTitle("With a picture")

            HStack {
                // A button shows its picture; a switch or a box leaves it out.
                Toggle("Lock", isOn: $locked)
                    .kind(.button)
                    .icon(.platform(.lock))
                    .shows(showsWords ? .automatic : .iconOnly)
                    .accessibilityIdentifier("toggle.lock")
                // One picture while on, another while off: the words name it.
                Toggle("Play", isOn: $playing)
                    .kind(.button)
                    .icon(on: .platform(.pause), off: .platform(.play))
                    .shows(.iconOnly)
                    .accessibilityIdentifier("toggle.play")
            }
            .spacing(8)

            SectionTitle("In a box of its own")

            HStack {
                // The box it is given is its face on and off: the padlock
                // shows its state, and a fill only where its look says so
                // while on.
                Toggle("Pin", isOn: $pinned)
                    .kind(.button)
                    .icon(on: .platform(.lock), off: .platform(.unlock))
                    .shows(.iconOnly)
                    .iconSize(18)
                    .background(.transparent)
                    .shape(.roundedRectangle(6))
                    .controlState(.on) { $0.background(fillsWhileOn ? Palette.accent.opacity(0.2) : .transparent) }
                    .accessibilityIdentifier("toggle.pin")
            }

            Toggle("Filled while on", isOn: $fillsWhileOn)
                .accessibilityIdentifier("toggle.fills")

            SectionTitle("Several of them")

            ForEach(Array(["Cheese", "Bacon", "Egg"].enumerated()), id: \.offset) { pair in
                let (index, name) = pair
                return Toggle(name, isOn: extras[index])
                    .kind(.checkbox)
                    .accessibilityIdentifier("toggle.extra.\(index)")
                    .tint(Palette.accent)
                    .onToggled { ticked in extras[index] = ticked }
                    .id(name)
            }

            Text(chosen.isEmpty ? "Nothing extra" : "With \(chosen.joined(separator: ", "))")
                .fontSize(15)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Automatic is the form this platform gives a setting; Button stays pressed while it is on, the form a "
            + "toolbar gives one, and shows its picture; given a box, it stands in it on and off. Tap the words: "
            + "they belong to the toggle, so they flip it, and a screen reader calls it by them. Command-Shift-L - "
            + "Ctrl+Shift+L off Apple's platforms - turns Sound from the keyboard. One choice of several is a "
            + "`Picker` offered as radio buttons.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }

    // listing: ToggleSample
    /// What is ticked, in the order the boxes are drawn.
    private var chosen: [String] {
        ["Cheese", "Bacon", "Egg"].enumerated().filter { extras[$0.offset] }.map { $0.element }
    }
    // listing: end
}
