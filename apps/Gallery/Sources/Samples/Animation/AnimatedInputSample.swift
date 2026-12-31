import StateUI

/// A slider's value and a stepper's - the two properties a USER can move,
/// both carried by the host. Two sliders and a stepper, and what differs is who
/// reads the value: the top caption PRINTS it in this body, the two below are
/// written from what the control SHOWS, read off it by its key.
struct AnimatedInputSample: SampleContent, ExampleContent {
    // listing: AnimatedInputSample
    /// The TOP slider's value. The caption above the slider PRINTS it, which
    /// makes the closure it sits in a reader - so every report the thumb
    /// makes builds that closure again, and nothing around it.
    @State private var volume = 0.2   // printed by this body: a reader

    /// The BOTTOM slider's value. Nothing here reads it: it is handed on as
    /// `$level` to the slider, and a binding makes no reader.
    ///
    /// `level` is where the value is GOING. What the slider SHOWS on its way
    /// there is read off the slider, `.samples(\.value)`, so a caption written
    /// from the reading counts its way along it where one converted from the
    /// state would jump to the destination at once.
    @State private var level = 0.2   // handed on: no reader

    /// What the two captions say, written by the readings and shown by the
    /// host: no body reads them.
    @State private var levelWords = "level · 20%"
    @State private var countWords = "count · 3"

    /// The stepper's value, declared the same way. Its caption matters more
    /// than the slider's: on some platforms a Stepper draws two buttons and
    /// no number, and there the caption above it is what shows the value.
    @State private var count = 3.0
    // listing: end

    static let id = "animatedInput"
    static let title = "Animated inputs"
    static let summary = "Two sliders over identical states - one also read by the page, one only handed on with `$`."

    // listing: AnimatedInputSample
    var body: some View {
        // Each part is a closure of its own and takes its own build reading,
        // which is what tells them apart.
        VStack {
            VStack {
                Text("A get")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                // A GET. The label below prints `volume`, which makes THIS
                // closure a reader of it - so every report the thumb makes
                // builds it.
                DebugInfoLabel()

                Text("volume · \(percent(volume))")
                    .font(.size(15))

                Slider($volume)
                    .accessibilityIdentifier("animatedInput.volume")
                    .accessibilityLabel("Volume")
                    .minimum(0)
                    .maximum(1)
                    .tint(Palette.subtle)

                button("Send the top one") {
                    // An assignment sends the thumb there under the law
                    // declared for the binding, and costs the one render this
                    // line asks for.
                    volume = volume < 0.5 ? 1 : 0
                }
            }
            .spacing(10)

            VStack {
                Text("A binding")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                DebugInfoLabel()

                // WORDS A READING WRITES: the text shows a state of its own,
                // handed on, so the words keep up with the thumb and cost no
                // render.
                Text($levelWords)
                    .font(.size(15))
                    .textColor(Palette.accent)

                // THE SAME DECLARATION as above, and the same spelling: what
                // differs is that nothing here reads `level` at build.
                Slider($level)
                    .accessibilityIdentifier("animatedInput.level")
                    .accessibilityLabel("Level")
                    .minimum(0)
                    .maximum(1)
                    .tint(Palette.accent)
                    // WHAT THE SLIDER SHOWS, read off it by its key - under the
                    // hand or sent. Each value comes once the frame showing it
                    // is shown, and the words are written only where they
                    // change.
                    .samples(\.value) { shown in
                        let next = "level · \(percent(shown))"
                        if levelWords != next { levelWords = next }
                    }

                button("Send the bottom one") {
                    // A COMMAND GOES TO THE STATE'S CHANNEL, which is there while
                    // a view shows the state - here the slider.
                    try await $level.motionChannel?
                        .move(to: level < 0.5 ? 1 : 0, .eased(.milliseconds(900), curve: .cubicInOut))
                        .result()
                }
            }
            .spacing(10)

            VStack {
                DebugInfoLabel()

                Text($countWords)
                    .font(.size(15))
                    .textColor(Palette.accent)

                Stepper($count)
                    .accessibilityIdentifier("animatedInput.count")
                    .accessibilityLabel("Count")
                    .minimum(0)
                    .maximum(20)
                    .step(1)
                    .alignment(horizontal: .start)
                    .samples(\.value) { shown in
                        let next = "count · \(Int(shown.rounded()))"
                        if countWords != next { countWords = next }
                    }

                button("Send the stepper to 12") {
                    try await $count.motionChannel?.move(to: 12, .eased(.milliseconds(800))).result()
                }
            }
            .spacing(10)
        }
        .spacing(10)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The build count each half takes is what tells them apart. The top "
                + "caption PRINTS `volume`, which makes the closure it sits in a "
                + "reader, so every report the thumb makes builds that closure again, "
                + "and nothing around it. `level` is handed on as `$level` to the "
                + "slider, and a binding makes no reader: a drag and a movement leave "
                + "the count where it was.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("THAT IS THE WHOLE RULE. A value read in a body - a get - makes the "
                + "body a reader, and a write to the state renders it. A value handed "
                + "on as `$x` - to a control, a modifier, a child or an engine - makes "
                + "no reader, and the host carries it with nothing rebuilt. Where a "
                + "body must show a value that moves, it reads it and pays a render "
                + "per report, or `.samples(\\.value, into:, .every(.milliseconds(100)))` holds a "
                + "reading to ten a second; where it need not, words a reading writes show it "
                + "for nothing.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("AND A READING THAT MUST KEEP UP READS THE CONTROL. `level` is where "
                + "the value is GOING, from the first millisecond; what the slider SHOWS "
                + "on its way is read off the slider by its key, `.samples(\\.value)` - "
                + "so a caption written from the reading counts its way along it "
                + "where one converted from the state itself would jump to the "
                + "destination at once. What steers the value is its channel, there "
                + "while a view shows it: `try $level.motionChannel?.move(to:)` and "
                + "`.stop()`.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Both captions are written by A READING OF WHAT THE CONTROL SHOWS - "
                + "`.samples(\\.value) { shown in … }` - delivered once the frame "
                + "showing it is shown, and only where the value changed, so a drag "
                + "and a movement both cost the arithmetic and no "
                + "renders. The stepper needs its caption more than "
                + "the slider does: on some platforms a Stepper draws two buttons and "
                + "no number, and there the caption is what shows the value.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: AnimatedInputSample
    /// Whole percent, written by hand - a formatter is Foundation.
    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    /// One of the buttons, all of which look the same.
    private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
        Button(caption, policy: .cancelPrevious, action: act)
    }
    // listing: end
}
