import StateUI

/// Several movements in the air at once: each starts as it is sent, and is
/// awaited apart.
@MainActor
struct ConcurrentAnimationSample: SampleContent, ExampleContent {
    // listing: ConcurrentAnimationSample
    @State private var playing = false

    /// One driven state per bar. FOUR of them rather than an array, because a
    /// driven state is ONE image the host reads: a binding into an array has no
    /// image of its own, so there would be nothing for the host to read a bar's
    /// place off. Four names is what four independent movements cost.
    @State private var hop0 = 0.0
    @State private var hop1 = 0.0
    @State private var hop2 = 0.0
    @State private var hop3 = 0.0

    /// What the stage is washing to - a `Color(light:dark:)`, driven: the host
    /// carries the half in force, and a change of theme carries it to the
    /// other half.
    @State private var wash = Palette.accent

    /// How opaque the caption is.
    @State private var breath = 1.0

    /// The four bars, in order - one place to write the list, read by both the
    /// view and the beat.
    private var bars: [Binding<Double>] { [$hop0, $hop1, $hop2, $hop3] }
    // listing: end

    static let id = "concurrentAnimation"
    static let title = "At the same time"
    static let summary = "Movements of different lengths, overlapping rather than queueing."

    // listing: ConcurrentAnimationSample
    var body: some View {
        VStack {
            ZStack {
                VStack {
                    HStack {
                        ForEach(Array(bars.enumerated()), id: \.offset) { bar in
                            Rectangle()
                                .fill(Palette.onAccent)
                                .translationY(bar.element)
                                .width(14)
                                .height(46)
                                .verticalAlignment(.end)
                        }
                    }
                    .spacing(10)
                    .horizontalAlignment(.center)
                    .height(92)

                    Text("in concert")
                        .opacity($breath)
                        .fontSize(15)
                        .textColor(Palette.onAccent)
                        .horizontalTextAlignment(.center)
                }
                .spacing(4)
                .padding(16)
            }
            .style(.card)
            .background($wash)
            .stroke(.transparent)
            .shape(.roundedRectangle(12))

            HStack {
                button("Play") {
                    playing = true

                    var n = 0

                    while playing {
                        let finished = try await beat(n)
                        n += 1

                        // A beat that did not run to the end is what Stop
                        // produces, and starting another over it would fight
                        // whoever pressed it.
                        if !finished { playing = false }
                    }

                    try await $breath.motionChannel?.move(to: 1, .eased(.milliseconds(200))).result()
                }
                .isEnabled(!playing)

                button("Stop") {
                    playing = false

                    // One stop per state, each leaving the value where it had
                    // got to, so the bars have somewhere honest to come home
                    // from.
                    try $wash.motionChannel?.stop()
                    try $breath.motionChannel?.stop()

                    for bar in bars {
                        guard let channel = bar.motionChannel else { continue }
                        try channel.stop()
                        try await channel.move(to: 0, .eased(.milliseconds(120))).result()
                    }
                }
                .isEnabled(playing)
            }
            .spacing(8)
            .horizontalAlignment(.center)
        }
        .onDestroying {
            playing = false
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("One press, and three things move at once for as long as it runs: "
                + "the wash across the stage, the caption breathing, and the bars "
                + "hopping one after another inside both. Every one of them is a DRIVEN "
                + "state: the host reads the value off the state on its own frames, so "
                + "a whole beat costs no renders at all however many things are "
                + "moving inside it. A movement starts the moment it is sent - "
                + "`move(to:)` answers it, and its `result()` waits - which is why the "
                + "wash, the breath and the hop of the moment are three in the air "
                + "together.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The four bars are FOUR states, one each, because a driven state is "
                + "one image the host reads - a binding into an array of numbers has no "
                + "image of its own, so there would be nothing to read a bar's place off. "
                + "The list of bindings is what keeps the loop short.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Where it is going and where it has got to are two readings: `breath` is "
                + "0.25 from the moment the movement is sent, while a reading of the view, "
                + "`samples(…)`, says what is on the screen. That is what lets one movement follow another with "
                + "nothing to put back afterwards.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Awaiting the two long ones at the BOTTOM is what keeps this a loop "
                + "rather than a pile: a beat is over when the longest thing in it is "
                + "over, so the next color never starts over the one before it. Stop is "
                + "stop() on each state, and each leaves its value where it stood - "
                + "which is what the bars then come home from.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: ConcurrentAnimationSample
    /// One beat: two long movements spanning it, the bars hopping inside them.
    ///
    /// - Parameter n: which beat this is, which decides the color it washes to.
    /// - Returns: whether everything in it ran to the end. False is what Stop
    ///   produces, through `stop()` on each of the states.
    private func beat(_ n: Int) async throws -> Bool {
        // A movement starts as it is sent and is awaited apart, so both of these
        // are running while the bars below hop. Each is its own value on its own
        // state, and the host carries all three on the same frames.
        guard let wash = $wash.motionChannel, let breath = $breath.motionChannel else { return false }
        let washing = try wash.move(to:
            n.isMultiple(of: 2) ? Palette.brand : Palette.accent,
            .eased(.milliseconds(1200), curve: .cubicInOut))

        let breathing = try breath.move(to: 0.25, .eased(.milliseconds(600), curve: .cubicInOut))

        // 4 bars x 300ms = the 1200ms the wash takes, so the wave crosses the
        // stage exactly once per color. A hop that did not run to the end is
        // Stop, and the bars after it must not start: each would be a fresh
        // movement over the one being stopped.
        var hopped = true

        for bar in bars {
            guard let channel = bar.motionChannel else { hopped = false; break }
            let up = try await channel.move(to: -26, .eased(.milliseconds(150))).result()
            guard case .reached = up else { hopped = false; break }

            let down = try await channel.move(to: 0, .eased(.milliseconds(150), curve: .cubicIn)).result()
            guard case .reached = down else { hopped = false; break }
        }

        // Awaited at the BOTTOM: the beat is over when the longest thing in it
        // is over, not when the last one started is. Each movement has its
        // own result: one stopped says nothing of the others.
        let washed = try await washing.result()
        let breathed = try await breathing.result()

        try await breath.move(to: 1, .eased(.milliseconds(300), curve: .cubicInOut)).result()

        guard hopped, case .reached = washed, case .reached = breathed else { return false }
        return true
    }

    /// One of the buttons, both of which look the same: a press while its run
    /// is under way is let go.
    private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
        Button(caption)
            .onClicked(policy: .ignoreWhileRunning, act)
    }
    // listing: end
}
