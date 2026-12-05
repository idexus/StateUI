import StateUI

/// Three roads to the same animated number, and what each one costs.
struct PacedStateSample: SampleContent, ExampleContent {
    static let id = "paced"
    static let title = "A state on a cadence"
    static let summary = "One animated value shown three ways - converted, read, and sampled ten times a second."

    // listing: PacedStateSample
    /// What the host animates. A write puts the DESTINATION on it at once, and
    /// the host animates the control there on its own frames.
    @State private var fade = 1.0

    /// The reading the second block shows on every frame: where its swatch
    /// stands. An ordinary state, so an ordinary get reads it.
    @State private var atFrame = 1.0

    /// The reading the third block shows: where its swatch stood when the
    /// reading was taken, at most ten times a second.
    @State private var shown = 1.0

    /// Whether the view taking the samples stands, and how many it has taken.
    /// Once it leaves, no sample comes - not even one already booked.
    @State private var sampling = true
    @State private var taken = 0

    var body: some View {
        // One animated value, shown three ways.
        VStack {
            // A CONVERTER. The words are worked out from the destination as
            // it is written, and the host wears them, so nothing here is
            // described again - this count stands still for the whole animation.
            VStack {
                DebugInfoLabel()
                    .accessibilityIdentifier("paced.converted.builds")

                Text($fade.convert { "going to \(Int($0 * 100))%" })
                    .fontSize(17)
            }
            .spacing(4)
            .padding(14)
            .background(Palette.well)

            // A READING ON EVERY FRAME. Its swatch shows the value, and the
            // reading of it lands in a state this closure reads - the host says
            // where the swatch stands every frame it moves, so the closure is
            // built again on every one of them, printing a number that moves
            // because the value does.
            VStack {
                DebugInfoLabel()

                Text("at \(Int(atFrame * 100))%")
                    .fontSize(17)

                swatch.samples(\.opacity, into: $atFrame)
            }
            .spacing(4)
            .padding(14)
            .background(Palette.well)

            // A READING, ten times a second, into an ordinary state. Same
            // number, at most ten builds a second - while the view asking
            // for it stands.
            if sampling {
                VStack {
                    DebugInfoLabel()

                    Text("at \(Int(shown * 100))%")
                        .fontSize(17)

                    swatch.samples(\.opacity, into: $shown, .every(.milliseconds(100)))
                }
                .spacing(4)
                .padding(14)
                .background(Palette.well)
            }

            // The count reads the samples in a closure of its own, so a sample
            // builds these words and nothing beside them.
            VStack {
                Text("\(taken) samples taken")
                    .accessibilityIdentifier("paced.taken")
                    .onChanged(shown) { taken += 1 }
            }

            Toggle("Sample", isOn: $sampling).kind(.switch)
                .accessibilityIdentifier("paced.sampling")

            Rectangle()
                .fill(Palette.accent)
                .height(60)
                .cornerRadius(8)
                .opacity($fade)

            HStack {
                Button("Fade")
                    .accessibilityIdentifier("paced.fade")
                    .accessibilityLabel("Fade the box out")
                    .onClicked { try $fade.motionChannel?.move(to: 0.1, .eased(.milliseconds(2000))) }

                Button("Back")
                    .accessibilityIdentifier("paced.back")
                    .accessibilityLabel("Bring the box back")
                    .onClicked { try $fade.motionChannel?.move(to: 1, .eased(.milliseconds(2000))) }
            }
            .spacing(12)
            .horizontalAlignment(.center)
        }
        .spacing(12)
    }

    /// A thin bar showing the value: what a reading reads.
    private var swatch: Rectangle {
        Rectangle()
            .fill(Palette.accent)
            .height(4)
            .opacity($fade)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Press Fade and read the three counts. The first stands still for the "
                + "whole two seconds, the second counts up once a frame, the third about "
                + "ten times a second. One value, three ways of showing it, and the "
                + "difference between them is the whole of what this page is about.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Press Fade and turn Sample off before the box lands: the samples taken "
                + "stop at once. A reading belongs to the view asking for it, and one "
                + "already booked for the next tenth of a second never comes once that "
                + "view has gone.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A state is at its value the moment it is written. `move(to:)` puts "
                + "the destination on the state at once and the host animates the control "
                + "there - which is what lets the box travel without a single render. "
                + "`fade` is that destination; a reading of a view showing it - "
                + "`.samples(\\.opacity, into: $shown)` - says where it has got to.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A reading on every frame is a build per frame. The host says where the "
                + "value is on every frame it moves, and a closure that prints it asks to "
                + "see every one of them. A closure that prints `fade` alone is built once "
                + "per write, the destination never moving in between. That is the honest "
                + "cost of a moving number, and why the first block is a converter.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A reading is the middle road: where the value had got to when the "
                + "sample was taken, copied into an ordinary state. It stops by itself, "
                + "because a reading writes only what changed and the host stops sending "
                + "the moment the value lands. Reach for a converter where the value is "
                + "only shown, since it costs no render at all; a reading where it decides "
                + "which views there are while it travels; an engine sampling the state "
                + "where every frame matters and no body need be built.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
