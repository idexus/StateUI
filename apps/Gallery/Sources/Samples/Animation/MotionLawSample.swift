import StateUI

/// A value that changes TRAVELS - under the default law, a spring or a long
/// eased one - or, under `.none`, arrives at once.
struct MotionLawSample: SampleContent, ExampleContent {
    static let id = "motion"
    static let title = "Motion"
    static let summary = "Assign the state and the control travels there - at a length, on a spring, or not at all."

    var examples: [Example] {
        [Example(self), Example(ChangeAwaited())]
    }

    // listing: MotionLawSample
    static let laws = ["Spring", "Long and slow", "None", "Eased 200ms"]

    static func law(_ index: Int) -> MotionLaw {
        switch index {
        case 0: .spring(response: .milliseconds(320))
        case 1: .eased(.milliseconds(900), curve: .sineInOut)
        case 2: .none
        default: .standard
        }
    }

    @State private var law = 1
    @State private var wide = false
    @State private var warm = false
    @State private var reach = 120.0

    var body: some View {
        // NOTHING HERE SAYS "ANIMATE". A value that changes is a setpoint: the
        // tree says where the panel is going and the host carries it there.
        VStack {
            // The panels are described from `wide`, `warm` and `law`, read
            // here, so a press builds this closure once and the host animates
            // the rest.
            DebugInfoLabel()

            Text("A change that travels")
                .font(.size(11))
                .letterSpacing(1)
                .textColor(Palette.subtle)

            panel(travels: true)

            Text("The same, told to stay still")
                .font(.size(11))
                .letterSpacing(1)
                .textColor(Palette.subtle)

            panel(travels: false)

            Text("The same, holding only its size still")
                .font(.size(11))
                .letterSpacing(1)
                .textColor(Palette.subtle)

            sized()

            HStack {
                Button("Size") { wide.toggle() }
                Button("Color") { warm.toggle() }
            }
            .spacing(8)

            HStack {
                Picker(Array(Self.laws.indices), selection: $law) { Self.laws[$0] }
                Spacer()
            }

            Text("A move's own law, then the one declared for the value")
                .font(.size(11))
                .letterSpacing(1)
                .textColor(Palette.subtle)

            Rectangle()
                .fill(Palette.brand)
                .width($reach)
                .height(24)
                .cornerRadius(6)
                .alignment(horizontal: .start)

            HStack {
                // The law given here is this move's alone...
                Button("Slow move") {
                    try $reach.motionChannel?.move(to: 300, .eased(.milliseconds(2000), curve: .sineInOut))
                }
                // ...and a plain write travels on the spring declared below.
                Button("Back") { reach = 120 }
            }
            .spacing(8)
        }
        .spacing(10)
        // THE LAW FOR `reach`, wherever it is shown: a write naming none
        // travels under it.
        .motionLaw(.spring(response: .milliseconds(320)), for: $reach)
    }

    /// One panel, either traveling at the chosen law or arriving at once.
    private func panel(travels: Bool) -> some View {
        // `.motionLaw` is per view: the chosen law, or `.none` to arrive at once.
        Rectangle()
            .fill(warm ? Palette.accent : Palette.brand)
            .width(wide ? 300 : 120)
            .height(wide ? 110 : 56)
            .cornerRadius(wide ? 28 : 8)
            .alignment(horizontal: .start)
            .motionLaw(travels ? Self.law(law) : .none)
    }

    /// The same panel with a LAW FOR ITS SIZE: everything travels except
    /// its size, which `.size` takes to be its width and its height - its
    /// corners are its shape, and travel with the rest.
    private func sized() -> some View {
        Rectangle()
            .fill(warm ? Palette.accent : Palette.brand)
            .width(wide ? 300 : 120)
            .height(wide ? 110 : 56)
            .cornerRadius(wide ? 28 : 8)
            .alignment(horizontal: .start)
            .motionLaw(Self.law(law))
            .motionLaw(.none, .size)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Press Size or Color. The first panel travels, the second "
                + "arrives immediately, and the third holds only its size still.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Pick a law to compare spring, slow, immediate and eased "
                + "motion. StateUI sends destinations; the host supplies the frames.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Press Slow move, then Back: the move takes two seconds, and Back "
                + "springs, because a law given to a move is that move's alone.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}

/// A change of the presentation awaited: what its writes started under one view, and how that ended.
struct ChangeAwaited: ExampleContent {
    // listing: ChangeAwaited
    @State private var shown = true
    @State private var far = false
    @State private var said = "-"

    /// A state the host carries, under the law the page declares for it.
    @State private var shift = 0.0

    // THE VIEW A CHANGE WATCHES: everything its writes move in here.
    @State private var panel = Control<Stack>()

    var body: some View {
        VStack {
            VStack {
                Text("Saved to the drafts")
                    .font(.size(15))
                    // DRIVEN: the host carries `shift` there, and the change
                    // that wrote it waits for the state to arrive.
                    .translationX($shift)

                Text("A moment ago")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    // A LINE OF ITS OWN PACE, inside the panel: the change
                    // waits for it as it does for the panel.
                    .opacity(shown ? 1 : 0)
                    .motionLaw(.eased(.milliseconds(1400)))
                    // AND A PLACE THE PANEL CARRIES IT TO, which sets out
                    // only as the panel is laid out: waited for all the same.
                    .alignment(horizontal: far ? .end : .start)
            }
            .spacing(4)
            .padding(16)
            .background(Palette.selected)
            .opacity(shown ? 1 : 0.15)
            .motionLaw(.eased(.milliseconds(700)))
            .control(panel)

            HStack {
                // THE WRITES RUN AT ONCE; what is awaited is what they
                // started. Each press is a run of its own, so a press before
                // the last has ended is heard beside it.
                Button(shown ? "Hide" : "Show", policy: .runConcurrently, action: toggleShown)
                    .accessibilityIdentifier("change.toggle")

                Button("Move", policy: .runConcurrently, action: move)
                    .accessibilityIdentifier("change.move")

                Button("Slide", policy: .runConcurrently, action: slide)
                    .accessibilityIdentifier("change.slide")
            }
            .spacing(8)

            Text("the change · \(said)")
                .accessibilityIdentifier("change.said")
                .font(.size(13))
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
        .motionLaw(.eased(.milliseconds(900)), for: $shift)
    }

    private func toggleShown() async throws {
        try await watch(try panel.presentationChange { shown.toggle() })
    }

    private func move() async throws {
        try await watch(try panel.presentationChange { far.toggle() })
    }

    private func slide() async throws {
        try await watch(try panel.presentationChange { shift = shift == 0 ? 60 : 0 })
    }

    /// Says how `change` ended, once every movement it started has.
    private func watch(_ change: PresentationChange) async throws {
        said = "under way"
        switch try await change.settled() {
        case .settled: said = "settled"
        case .interrupted: said = "interrupted"
        case .notPresented: said = "not presented"
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Press Hide: the line reads `under way` until the slower of the two fades has ended, then "
            + "`settled`. Press again before that: the first change says `interrupted`, and the second "
            + "goes on to `settled`. Move sends the small line across the panel, and the change waits "
            + "for it to arrive. Slide writes a state the host carries the first line by.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
