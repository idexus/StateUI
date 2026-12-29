import StateUI

/// An on/off setting in each of its forms - the platform's own, a switch, a check box, a button - reporting each flip
/// as the value it now has; buttons showing their pictures; and several check boxes at once.
struct ToggleSample: SampleContent, ExampleContent {
    // listing: ToggleSample
    @State private var soundOn = true
    @State private var showsWords = true
    @State private var boldWords = false
    @State private var kind = ToggleKind.automatic
    @State private var alignment = HorizontalAlignment.fill
    @State private var said = "not flipped yet"
    @State private var extras = [false, false, false]
    @State private var locked = false
    @State private var starred = false
    @State private var playing = false
    @State private var pinned = false
    @State private var fillsWhileOn = false

    static let kinds: [ToggleKind] = [.automatic, .switch, .checkbox, .button]
    static let alignments: [HorizontalAlignment] = [.fill, .start, .center, .end]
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
                // Another kind is another control, made anew on the same
                // state and words.
                .kind(kind)
                .accessibilityIdentifier("toggle.sound")
                .tint(Palette.accent)
                // The keys turn it as a click does, whatever turned it last.
                .keyboardShortcut("l", modifiers: [.primary, .shift])
                // Its control alone, its words out of sight still naming it.
                .shows(showsWords ? .automatic : .iconOnly)
                // Its words take a text's look in every kind.
                .font(.weight(boldWords ? .semibold : .regular))
                // Runs after the binding's write-back, carrying what the
                // toggle NOW is.
                .onToggled { on in said = on ? "flipped on" : "flipped off" }
                // Filling its row, a switch's words stand at the start and
                // the switch at the end; aligned, it is as wide as the two.
                .alignment(horizontal: $alignment)

            Toggle("Words beside it", isOn: $showsWords)
                .accessibilityIdentifier("toggle.words")

            Toggle("Bold words", isOn: $boldWords)
                .accessibilityIdentifier("toggle.bold")

            Picker(Self.kinds, selection: $kind) { "\($0)".titled }
                .accessibilityIdentifier("toggle.kind")
                .accessibilityLabel("Kind")
                .kind(.segmented)

            Picker(Self.alignments, selection: $alignment) { "\($0)".titled }
                .accessibilityIdentifier("toggle.alignment")
                .accessibilityLabel("Alignment")
                .kind(.segmented)

            Text(soundOn ? "on" : "off")
                .font(.size(15))
                .textAlignment(horizontal: .center)

            Text(said)
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            SectionTitle("With a picture")

            HStack {
                // A button shows its picture; a switch or a box leaves it out.
                Toggle(isOn: $locked) { Label("Lock", icon: .lock) }
                    .kind(.button)
                    .shows(showsWords ? .automatic : .iconOnly)
                    .accessibilityIdentifier("toggle.lock")
                // One picture while on, another while off: the label reads
                // the state, and its words name what is set.
                Toggle(isOn: $starred) {
                    Label("Star", icon: starred ? "menu_star_on.png" : "menu_star.png").iconSize(20)
                }
                .kind(.button)
                .shows(.iconOnly)
                .accessibilityIdentifier("toggle.star")
                // Words that say what a press will do are a button's.
                Button {
                    playing.toggle()
                } label: {
                    playing ? Label("Stop", icon: .pause) : Label("Play", icon: .play)
                }
                .accessibilityIdentifier("toggle.play")
            }
            .spacing(8)

            SectionTitle("In a box of its own")

            HStack {
                // The box it is given is its face on and off: the padlock
                // shows its state, and a fill only where its look says so
                // while on.
                Toggle(isOn: $pinned) { Label("Pin", icon: pinned ? .lock : .unlock).iconSize(18) }
                    .kind(.button)
                    .shows(.iconOnly)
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
                .font(.size(15))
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
            .font(.size(12))
            .textColor(Palette.subtle)
    }

    // listing: ToggleSample
    /// What is ticked, in the order the boxes are drawn.
    private var chosen: [String] {
        ["Cheese", "Bacon", "Egg"].enumerated().filter { extras[$0.offset] }.map { $0.element }
    }
    // listing: end
}
