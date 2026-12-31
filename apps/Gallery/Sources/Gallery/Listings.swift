// The code each example shows, by name - written by SampleListingsTests from the regions the
// sources mark `// listing: <name>`. Change the marked code, never this file.

/// The code each example shows, by the name its region is marked with.
enum Listings {
    /// Every listing, by name: the code every host runs, and a host's own where a host's build shows it.
    static let all: [String: String] = shared.merging(ofHosts) { shared, _ in shared }

    /// The code every host runs, by name.
    private static let shared: [String: String] = [
        "AboutScene": #"""
        // Sources/Samples/Windows/AboutScene.swift
        extension WindowKind where Value == Void {
            /// About the gallery: one window for the whole application.
            static let about = WindowKind("gallery.about")
        }

        /// About the gallery: one window for the whole application, in a scene of its
        /// own. It belongs to no other scene, so it stands while the gallery's windows
        /// open and close, and `application.openWindow(.about)` opens it from any of
        /// them - or answers `WindowError.alreadyOpen`. See `ScenesSample`.
        struct AboutScene: Scene {
            var body: some Scene {
                Window(.about) { AboutPage() }
            }
        }
        """#,
        "AccessibilitySettingsSample": #"""
        // Sources/Samples/Environment/AccessibilitySettingsSample.swift
        /// The settings, as the host last reported them.
        @Environment(\.device) var device

        var body: some View {
            let settings = device.accessibility

            return VStack {
                // Each setting is read here, so a change to one builds this
                // closure.
                DebugInfoLabel()

                Text("less motion · \(settings.reducesMotion ? "on" : "off")")
                    .font(.size(15))
                Text("more contrast · \(settings.prefersHigherContrast ? "on" : "off")")
                    .font(.size(15))
                Text("screen reader · \(settings.isScreenReaderOn ? "on" : "off")")
                    .font(.size(15))
                Text("words · \(Int((settings.textScale * 100).rounded())) %")
                    .font(.size(15))

                // A rule drawn stronger where the user asked for more contrast.
                Rectangle()
                    .fill(settings.prefersHigherContrast ? Palette.accent : Palette.outline)
                    .height(settings.prefersHigherContrast ? 3 : 1)
                    .accessibilityPresence(.hidden)
            }
            .spacing(10)
        }
        """#,
        "AcrossList": #"""
        // Sources/Samples/Collections/ItemsViewSample.swift
        static let tags = [
            "State", "Binding", "Channel", "Engine", "Motion", "Placement", "Environment", "Scene", "Window",
            "Page", "Handle", "Style", "Theme", "Gesture", "Frame", "Conversion", "Sample", "Identity", "Session",
            "Persistence",
        ]

        var body: some View {
            VStack {
                DebugInfoLabel()

                // A row: one card beside another, each as wide as it says.
                ItemsView(1...200) { number in
                    Text("Card \(number)")
                        .font(.size(14))
                        .textAlignment(horizontal: .center, vertical: .center)
                        .width(120)
                        .background(Palette.well)
                }
                .layout(.row(spacing: 8))
                .height(80)

                // Each tag as wide as its word.
                ItemsView(Self.tags) { tag in
                    Text(tag)
                        .font(.size(13))
                        .padding(horizontal: 14, vertical: 0)
                        .textAlignment(vertical: .center)
                        .background(Palette.raised)
                }
                .layout(.row(spacing: 8))
                .height(40)
            }
            .spacing(12)
        }
        """#,
        "AdaptiveFieldsSample": #"""
        // Sources/Samples/CustomLayout/AdaptiveFieldsSample.swift
        /// The size of the whole layout and one placement per field, in order.
        struct Plan {
            var size = Size.zero
            var placements: [Placement] = []
        }

        @State private var name = "Ada"
        @State private var city = "London"

        /// The slider sets the maximum width of the layout.
        @State private var room = Self.widest
        private static let widest = 300.0

        /// The narrowest a field stands.
        static let leastWidth = 110.0

        var body: some View {
            VStack {
                // The fields and the available width are enough to choose a layout.
                Layout([0, 1]) { index in
                    TextField(index == 0 ? $name : $city)
                        .accessibilityIdentifier(index == 0 ? "adaptive.name" : "adaptive.city")
                        .minimumWidth(Self.leastWidth)
                } placements: { context in
                    // Place each field in the space the parent assigned.
                    Self.plan(context).placements
                }
                // Use the same rule to tell the parent how much room to reserve.
                .measure { context in
                    Self.plan(context).size
                }
                .maximumWidth($room)
                .background(Palette.well)
                .accessibilityIdentifier("adaptive.fields")

                Layout([0, 1]) { index in
                    Button(index == 0 ? "Clear both fields" : "Clear", action: clear)
                        .accessibilityIdentifier("adaptive.clear.\(index)")
                } placements: { context in
                    let selected = Self.variant(context)
                    return context.subviews.indices.map { $0 == selected ? Placement(context.bounds) : .measureOnly }
                }
                .measure { context in context.subviews[Self.variant(context)].sizeThatFits() }
                .maximumWidth($room)

                Slider($room)
                    .accessibilityIdentifier("adaptive.room")
                    .accessibilityLabel("Room")
                    .minimum(160)
                    .maximum(Self.widest)
            }
            .spacing(16)
        }

        private func clear() {
            name = ""
            city = ""
        }

        private static func variant(_ context: some LayoutContext<Int>) -> Int {
            let full = context.subviews[0].sizeThatFits().width
            return (context.proposal.width ?? max(200, full)) >= max(200, full) ? 0 : 1
        }

        /// Share a row equally while each field gets its least width. Otherwise give each the full width.
        @MainActor
        static func plan(_ context: some LayoutContext<Int>) -> Plan {
            let fields = context.subviews
            let gap = 12.0
            // Two fields and the gap fit in 232 points, even inside a narrow example card.
            let row = Double(fields.count) * leastWidth + gap * Double(max(fields.count - 1, 0))
            let width = context.proposal.width ?? row
            let sideBySide = row <= width

            var plan = Plan()
            var (across, down) = (0.0, 0.0)
            for field in fields {
                let share = sideBySide ? (width - gap * Double(fields.count - 1)) / Double(fields.count) : width
                // Measure again at the width the field will receive.
                let height = field.sizeThatFits(width: share).height
                plan.placements.append(Placement(Rect(x: across, y: down, width: share, height: height)))
                plan.size.height = max(plan.size.height, down + height)
                if sideBySide { across += share + gap } else { down += height + gap }
            }
            plan.size.width = width
            return plan
        }
        """#,
        "AnalogClockSample": #"""
        // Sources/Samples/Animation/AnalogClockSample.swift
        @Environment(\.application) private var application
        @State private var ticking = false

        /// Whether the first reading of this visit has SET the clock. Traveling
        /// there from where the hands stand - noon, on the first visit - would
        /// sweep them round in a blur.
        @State private var started = false

        /// Which visit to this page the running loop belongs to. The page leaving
        /// ends its loop: its sleep throws. `visit` tells an earlier loop on a
        /// covered copy of this page that a newer visit took over.
        @State private var visit = 0

        /// The angle each hand is GOING to. Each hand's rotation is DRIVEN by
        /// this state, so the host turns the hand on its own frames and a tick
        /// costs no render at all.
        ///
        /// It only ever grows - a movement to 0 from 354 would turn the long way
        /// back - and each tick's target is this angle plus the FORWARD distance
        /// to where the time says the hand should point, so a wrap and the
        /// catch-up after a late tick are the same short movement.
        @State private var sAngle = 0.0
        @State private var mAngle = 0.0
        @State private var hAngle = 0.0

        /// Where each mark sits and how it is shaped: a bar on the quarters, a
        /// dot on the other hours, at radius 94 from the center. Written out
        /// because they are layout, not drawing - each is a small box pushed off
        /// center by margins, with no rotation anywhere.
        static let marks: [(x: Double, y: Double, wide: Double, tall: Double)] = [
            (0, -94, 4, 14), (47, -81.4, 5, 5), (81.4, -47, 5, 5),
            (94, 0, 14, 4), (81.4, 47, 5, 5), (47, 81.4, 5, 5),
            (0, 94, 4, 14), (-47, 81.4, 5, 5), (-81.4, 47, 5, 5),
            (-94, 0, 14, 4), (-81.4, -47, 5, 5), (-47, -81.4, 5, 5),
        ]

        var body: some View {
            Grid {
                // The hands are driven, and nothing here reads them: this stays
                // at one build while the clock runs.
                DebugInfoLabel()

                ZStack().style(.card)
                    .background(Palette.accentWash)
                    .stroke(Palette.accent)
                    .lineWidth(3)
                    .shape(.roundedRectangle(110))
                    .width(220)
                    .height(220)
                    .alignment(horizontal: .center, vertical: .center)

                // The marks are laid out, not rotated: a quarter gets a bar,
                // the other hours a dot, each pushed off center by margins -
                // margin(2x, 2y, 0, 0) shifts a centered view by (x, y).
                ForEach(Array(Self.marks.enumerated()), id: \.offset) { pair in
                    let (x, y, wide, tall) = pair.element
                    return Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(min(wide, tall) / 2)
                        .opacity(wide == tall ? 0.5 : 1)
                        .width(wide)
                        .height(tall)
                        .margin(start: 2 * x, top: 2 * y, end: 0, bottom: 0)
                        .alignment(horizontal: .center, vertical: .center)
                }

                hand($hAngle, length: 56, width: 6, color: Palette.text)
                hand($mAngle, length: 84, width: 4, color: Palette.text)
                hand($sAngle, length: 96, width: 2, color: Palette.brand)

                ZStack().style(.card)
                    .background(Palette.brand)
                    .stroke(.transparent)
                    .shape(.roundedRectangle(6))
                    .width(12)
                    .height(12)
                    .alignment(horizontal: .center, vertical: .center)
            }
            .alignment(horizontal: .fill)
            .onCreated {
                // The page leaving ends its loop: its sleep throws. `visit` tells
                // an earlier loop on a covered copy of this page that a newer
                // visit took over. The hands come back at the angles the state
                // kept, and the first reading below ASSIGNS the time rather than
                // flying through everything that passed while the page was away.
                visit += 1
                let mine = visit
                ticking = true
                started = false

                while ticking && visit == mine {
                    let lap = ContinuousClock.now
                    let time = try await application.clock.now()

                    // Where each hand should POINT, within one turn.
                    let second = Double(time.second) * 6
                    let minute = Double(time.minute) * 6 + Double(time.second) * 0.1
                    let hours = Double(time.hour % 12) * 30
                    let minutesPast = Double(time.minute) * 0.5
                    let secondsPast = Double(time.second) / 120
                    let hour = hours + minutesPast + secondsPast

                    if started {
                        // Advance by the forward distance only, so a wrap never
                        // spins back and a late tick catches up in one movement.
                        // The STATE is where the last movement was going, which
                        // is where the hand belongs now, so the arithmetic starts
                        // from it - never from where the host shows the hand,
                        // which is wherever it had got to when this reading came
                        // in. All three start as they are sent, and are awaited
                        // after; each is short, because the movement IS the tick.
                        let atSecond = sAngle
                        let atMinute = mAngle
                        let atHour = hAngle

                        let toSecond = atSecond + (second - atSecond).forwardTurn
                        let toMinute = atMinute + (minute - atMinute).forwardTurn
                        let toHour = atHour + (hour - atHour).forwardTurn

                        let s = try $sAngle.motionChannel?.move(to: toSecond, .eased(.milliseconds(260), curve: .backOut))
                        let m = try $mAngle.motionChannel?.move(to: toMinute, .eased(.milliseconds(300)))
                        let h = try $hAngle.motionChannel?.move(to: toHour, .eased(.milliseconds(300)))
                        try await s?.result()
                        try await m?.result()
                        try await h?.result()
                    } else {
                        // The first reading SETS the hands: `.none` puts each where
                        // it is and going nowhere, so nothing travels and nothing
                        // is awaited.
                        started = true
                        try $sAngle.motionChannel?.move(to: second, .none)
                        try $mAngle.motionChannel?.move(to: minute, .none)
                        try $hAngle.motionChannel?.move(to: hour, .none)
                    }

                    // Sleep to the NEXT whole second, not for a fixed while: the
                    // reading said how far into this one it was, the lap clock
                    // says what the movements used, and the difference is what
                    // keeps every tick landing just past the boundary.
                    let used = lap.duration(to: .now)
                    let wait = .milliseconds(1000 - time.millisecond) - used

                    if wait > .milliseconds(20) {
                        try await Task.sleep(for: wait)
                    }
                }
            }
            .onDestroying {
                ticking = false
            }
        }

        /// One hand: bottom at the face's center, rotating about that bottom.
        /// The bottom margin equals the length, so centering the margin box puts
        /// the hand's foot exactly on the middle - plain layout, no transforms.
        /// `.rotation(angle)` DRIVES the rotation from the state handed in, which
        /// is what makes a movement on that state turn this hand - on the host's
        /// own frames, with nothing described in between.
        private func hand(
            _ angle: Binding<Double>,
            length: Double, width: Double, color: Color
        ) -> some View {
            Rectangle()
                .fill(color)
                .rotation(angle)
                .width(width)
                .height(length)
                .margin(start: 0, top: 0, end: 0, bottom: length)
                .pivotY(1)
                .alignment(horizontal: .center, vertical: .center)
        }

        /// The forward distance to an angle within one turn, 0 up to but not 360.
        ///
        /// What lets a hand's angle only ever grow: the minute hand at 354 asked to
        /// show 0 steps +6, never -354. On the difference between two angles in
        /// degrees.
        extension Double {
            var forwardTurn: Double {
                let step = truncatingRemainder(dividingBy: 360)
                return step >= 0 ? step : step + 360
            }
        }
        """#,
        "AnimatedInputSample": #"""
        // Sources/Samples/Animation/AnimatedInputSample.swift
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

        /// Whole percent, written by hand - a formatter is Foundation.
        private func percent(_ value: Double) -> String {
            "\(Int((value * 100).rounded()))%"
        }

        /// One of the buttons, all of which look the same.
        private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
            Button(caption, policy: .cancelPrevious, action: act)
        }
        """#,
        "AnimatedPropertySample": #"""
        // Sources/Samples/Animation/AnimatedPropertySample.swift
        /// How the panel and its caption look: five values a button may move,
        /// each on its own.
        struct Panel {
            var background = AppColors.lineDark
            var height = 90.0
            var padding = Insets(16)
            var textColor = AppColors.ink
            var fontSize = 17.0
        }

        @State private var panel = Panel()   // handed on field by field: no reader

        var body: some View {
            VStack {
                // Each view is handed a FIELD of the state, `$panel.height`, and a
                // binding makes no reader: this stands at one build while five
                // of them travel. A button moves a field through its channel.
                DebugInfoLabel()

                ZStack {
                    Grid {
                        Text("A property, carried")
                            .font(size: $panel.fontSize)
                            .textColor($panel.textColor)
                            .alignment(horizontal: .center, vertical: .center)
                    }
                    .background(AppColors.violetLight)
                }
                .style(.card)
                .background($panel.background)
                .padding($panel.padding)
                .height($panel.height)
                .stroke(.transparent)
                .shape(.roundedRectangle(12))

                HStack {
                    button("Color") {
                        guard let background = $panel.background.motionChannel else { return }
                        let color = try background.move(to: AppColors.swiftOrangeDeep, .eased(.milliseconds(500)))
                        guard case .reached = try await color.result() else { return }

                        // The caption sits on the violet field inside the panel
                        // rather than on the panel itself, so what it goes to is
                        // white, the color that reads on that field.
                        try $panel.textColor.motionChannel?.move(to: AppColors.white, .eased(.milliseconds(500)))
                    }

                    button("Size") {
                        try $panel.height.motionChannel?.move(to: 160, .eased(.milliseconds(900), curve: .cubicInOut))
                    }

                    button("Padding") {
                        guard let padding = $panel.padding.motionChannel else { return }
                        let out = try padding.move(to: Insets(48), .eased(.milliseconds(400)))
                        guard case .reached = try await out.result() else { return }

                        try padding.move(to: Insets(16), .eased(.milliseconds(400)))
                    }
                }
                .spacing(8)
                .wraps(true)
                .alignment(horizontal: .center)

                HStack {
                    button("Text size") {
                        guard let size = $panel.fontSize.motionChannel else { return }
                        let grown = try size.move(to: 28, .eased(.milliseconds(400)))
                        guard case .reached = try await grown.result() else { return }

                        try size.move(to: 17, .eased(.milliseconds(400), curve: .cubicIn))
                    }

                    // Where the panel stands as this is pressed is where it
                    // stays, and the height the state holds from then on.
                    Button("Stop") { try $panel.height.motionChannel?.stop() }

                    button("Back") {
                        // EVERYTHING THE OTHER BUTTONS LEAVE CHANGED - the height
                        // and the two colors. The padding and the text size send
                        // themselves back, so there is nothing here for them.
                        try $panel.height.motionChannel?.move(to: 90, .eased(.milliseconds(400), curve: .cubicInOut))
                        try $panel.background.motionChannel?.move(to: AppColors.lineDark, .eased(.milliseconds(400)))
                        try $panel.textColor.motionChannel?.move(to: AppColors.ink, .eased(.milliseconds(400)))
                    }
                }
                .spacing(8)
                .wraps(true)
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// One of the buttons that move something, all of which look the same.
        private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
            Button(caption, policy: .cancelPrevious, action: act)
        }
        """#,
        "AnimationSample": #"""
        // Sources/Samples/Animation/AnimationSample.swift
        @State private var curve = Easing.linear

        /// The four values the card is drawn from, one per thing a button moves.
        ///
        /// Each is DRIVEN on the card below - the property is read off the state
        /// on the host's own frames rather than described - so a four-hundred
        /// millisecond movement costs no renders at all. A card that names none
        /// of them has nothing to move.
        @State private var fade = 1.0
        @State private var shift = 0.0
        @State private var scale = 1.0
        @State private var angle = 0.0

        static let curves: [Easing] = [.linear, .cubicInOut, .bounceOut, .backOut]

        var body: some View {
            VStack {
                // A curve chosen builds this closure once; the four movements are
                // the host's, so a button pressed builds nothing.
                DebugInfoLabel()

                ZStack {
                    Text("Animate me")
                        .font(.size(17))
                        .textColor(Palette.onBrand)
                        .padding(horizontal: 24, vertical: 16)
                }
                .style(.card)
                // Four DRIVEN properties. The host reads each off the state it
                // moves, so none is in a patch after the one that registers it.
                .opacity($fade)
                .translationX($shift)
                .scale($scale)
                .rotation($angle)
                .background(Palette.brand)
                .stroke(Palette.accent)
                .shape(.roundedRectangle(32))
                .alignment(horizontal: .center)

                Picker(Self.curves, selection: $curve, label: Self.name)
                    .accessibilityIdentifier("animation.curve")
                    .accessibilityLabel("Easing curve")
                    .placeholder("Easing")

                HStack {
                    // A movement answers HOW IT ENDED. Stop makes it `.stopped` -
                    // and a second press cancels this run, the buttons passing
                    // through `.cancelPrevious` - so the way back is taken only
                    // where the way out was `.reached`, which is what lets Stop
                    // leave the card where it stood.
                    button("Fade") {
                        guard let channel = $fade.motionChannel else { return }
                        let out = try await channel.move(to: 0.1, .eased(.milliseconds(400), curve: curve)).result()
                        if case .reached = out {
                            try await channel.move(to: 1, .eased(.milliseconds(400), curve: curve)).result()
                        }
                    }

                    // ONE movement, because the card only ever moves sideways. A
                    // diagonal would be a second state on translationY, sent
                    // beside this one before either is awaited, so the two land
                    // together.
                    button("Move") {
                        guard let channel = $shift.motionChannel else { return }
                        let out = try await channel.move(to: 60, .eased(.milliseconds(400), curve: curve)).result()
                        if case .reached = out {
                            try await channel.move(to: 0, .eased(.milliseconds(400), curve: curve)).result()
                        }
                    }

                    button("Scale") {
                        guard let channel = $scale.motionChannel else { return }
                        let out = try await channel.move(to: 1.4, .eased(.milliseconds(400), curve: curve)).result()
                        if case .reached = out {
                            try await channel.move(to: 1, .eased(.milliseconds(400), curve: curve)).result()
                        }
                    }

                    // A movement goes TO a value, never BY one, so a full turn is
                    // the author's arithmetic. The state is where the last one was
                    // headed, which is what makes the next press carry on from
                    // there rather than start over.
                    button("Spin") {
                        try await $angle.motionChannel?.move(to: angle + 360, .eased(.milliseconds(700), curve: curve)).result()
                    }
                }
                .spacing(8)
                .wraps(true)
                .alignment(horizontal: .center)

                // Whichever of them is moving; a state standing still is
                // unaffected. Each stop leaves the value where it had got to, so
                // the card stays exactly where the user saw it stop.
                button("Stop") {
                    try $fade.motionChannel?.stop()
                    try $shift.motionChannel?.stop()
                    try $scale.motionChannel?.stop()
                    try $angle.motionChannel?.stop()
                }
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// One of the buttons, all of which look the same.
        private func button(_ caption: String, _ act: @escaping EventHandler) -> Button {
            Button(caption, policy: .cancelPrevious, action: act)
        }

        /// What the picker calls a curve.
        static func name(_ curve: Easing) -> String {
            switch curve {
            case .cubicInOut: "Cubic in-out"
            case .bounceOut: "Bounce out"
            case .backOut: "Back out"
            default: "Linear"
            }
        }
        """#,
        "AppStyles.bars": #"""
        // Sources/Styles/AppStyles.swift
        // Where the host draws the bars' items itself - the Web - each
        // group stands in a light rounded box in a fine outline, its buttons
        // inset from it, a button standing alone in one of its own; its
        // buttons' words semibold, each a shade darker under the pointer and
        // pressed.
        Style<ToolbarGroup>(.toolbarGroup)
            .background(Palette.barItem)
            .shape(.roundedRectangle(12))
            .stroke(Palette.barItemEdge)
            .lineWidth(1)
            .padding(3)
            .spacing(2)
            .controlState(.hovered) { $0.stroke(Palette.barItemEdgeLit) }

        Style<Button>(.toolbarButton)
            .font(.weight(.semibold))
            .shape(.roundedRectangle(9))
            .controlState(.hovered) { $0.background(Color(light: .black, dark: .white).opacity(0.06)) }
            .controlState(.pressed) { $0.background(Color(light: .black, dark: .white).opacity(0.12)) }

        // At a page's foot the actions' words stand regular, the rest as above.
        Style<Button>(.toolbarButton(.bottom))
            .font(.weight(.regular))

        Style<Text>(.toolbarText)
            .textColor(Palette.subtle)
        Style<Text>(.toolbarText(.bottom))
            .font(.weight(.regular))
        Style<Label>(.toolbarLabel)
            .textColor(Palette.accent)
        Style<Label>(.toolbarLabel(.bottom))
            .font(.weight(.semibold))

        Style<Toggle>(.toolbarToggle)
            .font(.weight(.semibold))
            .shape(.roundedRectangle(9))
            .controlState(.hovered) { $0.background(Color(light: .black, dark: .white).opacity(0.06)) }
        """#,
        "AppStyles.linkKeys": #"""
        // Sources/Styles/AppStyles.swift
        extension StyleKey where Target == Link {
            /// A link in a box of its own.
            static let boxed = StyleKey("Boxed")
        }

        extension StyleKey where Target == Button {
            /// An action as its words alone, with no box of its own.
            static let wordsAlone = StyleKey("WordsAlone")
        }
        """#,
        "AppStyles.links": #"""
        // Sources/Styles/AppStyles.swift
        // An action as its words alone: no box, the gallery's accent, dimmed while it cannot be chosen.
        Style<Button>(.wordsAlone)
            .background(.transparent)
            .lineWidth(0)
            .padding(0)
            .textColor(Palette.accent)
            .controlState(.disabled) { $0.opacity(0.4) }

        // A link in a box: the gallery's accent under its words.
        Style<Link>(.boxed)
            .background(Palette.accent)
            .textColor(Palette.onAccent)
            .shape(.roundedRectangle(8))
            .padding(horizontal: 14, vertical: 8)
            .controlState(.disabled) { $0.opacity(0.4) }
        """#,
        "AppStyles.sample": #"""
        // Sources/Styles/AppStyles.swift
        // A page's own name for itself. Tight tracking, because a large
        // size at the default spacing reads loose.
        Style<Text>(.headline)
            .font(.size(32).weight(.bold))
            .letterSpacing(-0.5)
            .alignment(horizontal: .center)
            .textAlignment(horizontal: .center)

        // A PAIR, and the second is written from the first: everything
        // about the shape of a quotation is stated once here, and
        // "QuoteLoud" adds the one property that makes it loud. The Styles
        // sample draws both, one under the other.
        Style<Text>(.quote)
            .textColor(Palette.subtle)
            .font(.size(17).attributes(.italic))
            .letterSpacing(0.3)
            .textAlignment(horizontal: .center)

        Style<Text>(.quoteLoud)
            .basedOn(.quote)
            .textColor(Palette.accent)

        // Every button the gallery shows wears its violet - a style with no
        // key is every button's - in its platform's shape: on Apple's
        // platforms, Windows and the Web a capsule while it stands on one
        // line - its corners half a one-line button's height, kept as its
        // words wrap taller - rounded everywhere else; and
        // lower on the desktops and the Web, where a pointer presses it.
        // Held down on a phone or a tablet, it grows a breath and lights
        // up, under its own motion; elsewhere it presses as the
        // platform's own button does.
        Style<Button>()
            .textColor(Palette.onAccent)
            .background(Palette.accent)
            .lineWidth(0)
            #if APPKIT
            .shape(.roundedRectangle(15))
            #elseif UIKIT
            .shape(.roundedRectangle(21))
            #elseif WINUI
            .shape(.roundedRectangle(16))
            #elseif WEB
            .shape(.roundedRectangle(18))
            #else
            .shape(.roundedRectangle(10))
            #endif
            #if APPKIT || WINUI || GTK || WEB
            .padding(horizontal: 16, vertical: 6)
            #elseif UIKIT
            .padding(horizontal: 22, vertical: 10)
            #else
            .padding(horizontal: 16, vertical: 11)
            #endif
            #if UIKIT || ANDROID
            .controlState(.pressed) { $0
                .scale(1.05)
                .background(Palette.accentLit)
            }
            #endif
            .controlState(.disabled) { $0
                .textColor(Palette.disabled)
                .background(Palette.outline)
            }

        // A button's role chooses a style over the one above: it says
        // only what the role changes. The main action keeps the violet;
        // the way out steps back, and what destroys something is red -
        // each lit in its own color while held down on a phone or a
        // tablet.
        Style<Button>(role: .cancel)
            .textColor(Palette.text)
            .background(Palette.selected)
            #if UIKIT || ANDROID
            .controlState(.pressed) { $0.background(Palette.selectedLit) }
            #endif
        Style<Button>(role: .destructive)
            .textColor(Palette.danger)
            .background(Palette.dangerWash)
            #if UIKIT || ANDROID
            .controlState(.pressed) { $0.background(Palette.dangerWashLit) }
            #endif

        // A picture, its size and its room, for every button asking for
        // this style by its key; a disabled one shows another.
        Style<Button>(.picturedSave)
            .icon(.save)
            .iconSize(20)
            .iconSpacing(6)
            .controlState(.disabled) { $0.icon(.lock) }

        // A picker's presentation chooses a style as a button's role
        // does: the selected segment in the gallery's violet.
        Style<Picker>(kind: .segmented)
            .tint(Palette.accent)
        """#,
        "AppSwitcherSample": #"""
        // Sources/Samples/CustomLayout/AppSwitcherSample.swift
        import StateUIFoundation

        /// One running app: its name, which is its identity, and its picture -
        /// one of the gallery's groups' cards, as its home page shows them.
        struct RunningApp: Hashable {
            let name: String
            let art: ImageSource
        }

        /// Every app the switcher starts with.
        static let all = [
            RunningApp(name: "Fundamentals", art: "cat_fundamentals.png"),
            RunningApp(name: "Driven values", art: "cat_driven.png"),
            RunningApp(name: "Using state", art: "cat_state.png"),
            RunningApp(name: "Animation", art: "cat_animation.png"),
            RunningApp(name: "Controls", art: "cat_basicinput.png"),
            RunningApp(name: "Text & typing", art: "cat_text.png"),
            RunningApp(name: "Layout", art: "cat_layout.png"),
            RunningApp(name: "Styles", art: "cat_styles.png"),
            RunningApp(name: "Shapes", art: "cat_shapes.png"),
            RunningApp(name: "Gestures", art: "cat_gestures.png"),
        ]

        /// The apps still running, in order.
        @State private var apps = Self.all

        /// Which card is in front - the third, two older apps under it to the
        /// left - handed on with `$`, never read in the body.
        @State private var turn = 2.0

        var body: some View {
            let (count, running) = (apps.count, apps)

            return Grid {
                Grid {
                    Layout(running, id: \.name, parameters: $turn) { app in
                        AppCard(app: app, index: running.firstIndex(of: app) ?? 0, turn: $turn)
                    } placements: { context, turn in
                        (0..<count).map { place($0, turn, context.bounds) }
                    }
                    // THE HAND CARRIES THE CARD IN FRONT, a growing turn moving the
                    // cards left; let go, the run is thrown on as the gallery's
                    // home turns its cards: a spring that carries the hand on
                    // and settles on a card.
                    .interaction(
                        .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                            .reversed(true)
                            .range(0...Double(max(count - 1, 0)))
                            .snaps(.every(1))
                            .release(.projected(.spring(response: .milliseconds(500), damping: 0.8))))
                    // A FIRST MOVE UP is the card's, which says so itself, below:
                    // it follows the hand; let go high or fast, it flies off and
                    // the app closes - the others close up, the card in front
                    // staying in front.
                    .onItemDismissed { name in try close(name) }
                }
                .gridRow(0)
                .clipsContent(true)

                Button("Open all again", action: openAllAgain)
                    .alignment(horizontal: .center)
                    .gridRow(1)
            }
            .rows(.fill, .automatic)
            .rowSpacing(10)
        }

        private func openAllAgain() throws {
            apps = Self.all
            try put(2)
        }

        /// The app `name` closed: the others close up; one before the card in front keeps
        /// that card in front, and where the last closes, the parameters travel
        /// to the one before.
        private func close(_ name: String) throws {
            guard let leaving = apps.firstIndex(where: { $0.name == name }) else { return }
            let front = min(max(Int(turn.rounded()), 0), apps.count - 1)
            apps.remove(at: leaving)
            if leaving < front {
                try put(Double(front - 1))
            } else if front > apps.count - 1 {
                turn = Double(max(apps.count - 1, 0))
            }
        }

        /// The run put at `place` at once: through its channel where the cards show it, else written.
        private func put(_ place: Double) throws {
            guard let channel = $turn.motionChannel else { return turn = place }
            try channel.move(to: place, .none)
        }

        /// A card's size in `room`, and where its left edge stands `step` from
        /// the one in front: the next one over it to the right, a card apart;
        /// those before it nearer the room's left edge the farther under they
        /// go, and never past it.
        private func across(_ step: Double, in room: Rect) -> (width: Double, height: Double, left: Double) {
            // A card is its picture's shape, 400 by 560, under its icon's row.
            let width = min((room.height - 36 - 36) * 400 / 560, room.width * 0.66)
            let height = width * 560 / 400 + 36
            let middle = room.width / 2 - width / 2
            let behind = max(-step, 0)
            let edge = 0.0
            let left = step >= 0 ? middle + step * width * 0.84
                : edge + (middle - edge) * exp(-0.8 * behind)
            return (width, height, left)
        }

        /// Where the card at `index` stands, as a phone's switcher stands them,
        /// each later one over the one before, those under the front one a
        /// little smaller.
        private func place(_ index: Int, _ turn: Double, _ room: Rect) -> Placement {
            let step = Double(index) - turn
            let (width, height, left) = across(step, in: room)
            let behind = max(-step, 0)

            return Placement(
                Rect(x: left, y: (room.height - height) / 2, width: width, height: height),
                transform: .scale(1 - min(behind, 3) * 0.04),
                opacity: min(max(1.6 - behind * 0.6, 0), 1) * min(max(3 - step, 0), 1),
                zIndex: index)
        }

        /// One card: its icon and name over its window - its picture, cut to the
        /// card's corners; the icon is the same picture, small. Its name fades
        /// as the card goes under the one in front: a state of the card's own,
        /// which an engine sampling the parameters works out of where the run
        /// stands on each frame - the hand's place too - and the name's opacity
        /// wears.
        struct AppCard: View {
            let app: RunningApp
            let index: Int
            let turn: Binding<Double>

            @State private var named = 1.0

            var body: some View {
                Grid {
                    HStack {
                        ZStack { Image(app.art).contentMode(.fill) }
                            .shape(.roundedRectangle(7))
                            .clipsContent(true)
                            .width(28)
                            .height(28)
                        Text(app.name)
                            .font(.size(17).weight(.semibold))
                            .textColor(Palette.onBrand)
                            .lineBreak(.tailTruncation)
                            .opacity($named)
                            // The number is the opacity already: nothing animates it.
                            .motionLaw(.none, for: $named)
                    }
                    .spacing(10)
                    .gridRow(0)

                    ZStack { Image(app.art).contentMode(.fill) }
                        .shape(.roundedRectangle(26))
                        .clipsContent(true)
                        .gridRow(1)
                }
                .rows(.automatic, .fill)
                .rowSpacing(8)
                // Worked out of where the run stands on this frame, before the
                // frame is shown: the name keeps up in the hand and in a throw.
                .engine(sampling: turn) { _, shown in
                    let next = min(max(1 + (Double(index) - shown.value) / 0.6, 0), 1)
                    if named != next { named = next }
                    return .wait
                }
                // THE HAND TAKES THE CARD ITSELF where its first move goes up or
                // down; a first move sideways is the run's. Thrown 120 points
                // up - or as far as a throw would carry it - it is dismissed.
                .interaction(.drag(.vertical, begins: .directional).dismissal(directions: .up, threshold: 120))
            }
        }
        """#,
        "AppThemeSample": #"""
        // Sources/Samples/Styles/AppThemeSample.swift
        /// The application's information, where the theme is read.
        @Environment(\.application) var app

        var body: some View {
            VStack {
                // The theme is read here, so a change to it builds this
                // closure.
                DebugInfoLabel()

                Text("\(app.info.theme)")
                    .font(.size(34).weight(.bold))
                    .textAlignment(horizontal: .center)

                // LOGIC on the theme - a different WORD, not a color.
                // A color that differs by theme is Color(light:dark:),
                // which follows by itself.
                Text(app.info.theme == .dark
                    ? "lights off - a view can choose calmer artwork"
                    : "lights on - a view can choose vivid artwork")
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
            }
            .spacing(10)
        }
        """#,
        "AppearanceSample": #"""
        // Sources/Samples/Styles/AppearanceSample.swift
        /// The gallery's look, which every gallery window wears.
        let appearance: SessionAppearance

        /// The application, whose theme is held here.
        @Environment(\.application) private var application

        /// The device - a phone stands the two looks one under the other.
        @Environment(\.device) private var device

        /// The themes the application may hold, in the order they are offered.
        private static let themes: [(name: String, theme: Theme?)] = [
            ("The system's", nil), ("Light", .light), ("Dark", .dark),
        ]

        /// How the bars' items may stand, in the order they are offered.
        private static let barItemLooks: [(name: String, look: BarItemLook)] = [
            ("The Web's own", .automatic), ("Glass", .glass), ("Plain", .plain), ("Rounded", .rounded),
        ]

        /// The accents the application may hold, the platform's first.
        private static let accents: [(name: String, color: Color?)] =
            [("The platform's", nil)] + AccentChoice.own.map { ($0.name, $0.color(system: .accent, for: .bar)) }

        var body: some View {
            // Read here, so a theme held anywhere builds the picker again at its
            // new place.
            let application = self.application
            let themes = Self.themes
            let accents = Self.accents

            return VStack {
                // The theme first: which of the two looks below the gallery wears.
                SectionTitle("The theme")
                Picker(themes.map(\.theme), selection: application.$theme) { theme in
                    themes.first { $0.theme == theme }?.name ?? ""
                }
                    .accessibilityIdentifier("appearance.theme")
                    .accessibilityLabel("Theme")

                // The accent the platform draws its controls in, where the user
                // chooses none for the system.
                SectionTitle("The accent")
                Picker(accents.map(\.color), selection: application.$accentColor) { color in
                    accents.first { $0.color == color }?.name ?? ""
                }
                    .accessibilityIdentifier("appearance.accent")
                    .accessibilityLabel("Accent")

                // A glyph in the accent, and one in the color the platform
                // writes words in - the color a panel's tools wear.
                SectionTitle("The words color")
                HStack {
                    Button {} label: {
                        Label("In the accent", icon: .info)
                    }
                    .textColor(.accent)
                    .background(.transparent).lineWidth(0)
                    Button {} label: {
                        Label("In the words color", icon: .info)
                    }
                    .textColor(.text)
                    .background(.transparent).lineWidth(0)
                }
                .spacing(8)
                .wraps(true)

                #if WEB
                // The bars' items, which the Web draws itself: one look for both
                // bars, and one for the bar at a page's foot in its place.
                SectionTitle("The bars' items")
                Picker(Self.barItemLooks.map(\.look), selection: appearance.$barItemLook) { option in
                    Self.barItemLooks.first { $0.look == option }?.name ?? ""
                }
                    .accessibilityIdentifier("appearance.barItemLook")
                    .accessibilityLabel("Items on both bars")
                Toggle("Another look at the foot", isOn: appearance.$footHasItsOwnLook).kind(.switch)
                    .accessibilityIdentifier("appearance.footHasItsOwnLook")
                if appearance.footHasItsOwnLook {
                    Picker(Self.barItemLooks.map(\.look), selection: appearance.$footItemLook) { option in
                        Self.barItemLooks.first { $0.look == option }?.name ?? ""
                    }
                        .accessibilityIdentifier("appearance.footItemLook")
                        .accessibilityLabel("Items at the foot")
                }
                Text("Room between the groups at the foot")
                Slider(appearance.$footGroupSpacing)
                    .minimum(0).maximum(40)
                    .accessibilityIdentifier("appearance.footGroupSpacing")
                    .accessibilityLabel("Room between the groups at the foot")
                // The application's own style for them: one for every group and
                // every button on a bar, its states included (AppStyles.bars).
                Toggle("In the gallery's own style", isOn: appearance.$barsInOwnStyle).kind(.switch)
                    .accessibilityIdentifier("appearance.barsInOwnStyle")
                    .onToggled { owns in application.styles = AppStyles.sheet(barsInOwnStyle: owns) }
                #endif

                // A look for each theme: the gallery wears the one of the theme in
                // force, and changes with it. Side by side where there is room,
                // one under the other on a phone.
                if device.info.formFactor == .phone {
                    LookColumn(title: "Light", dark: false, appearance: appearance)
                    LookColumn(title: "Dark", dark: true, appearance: appearance)
                } else {
                    Grid {
                        LookColumn(title: "Light", dark: false, appearance: appearance)
                            .gridColumn(0)
                        LookColumn(title: "Dark", dark: true, appearance: appearance)
                            .gridColumn(1)
                    }
                    .columns(.fill, .fill)
                    .columnSpacing(16)
                }
            }
            .spacing(10)
            #if WEB
            .toolbar(.bottom) {
                Text("The bar at the foot")
                Button("Light") { application.theme = .light }
                Button("Dark") { application.theme = .dark }
            }
            #endif
        }

        /// One theme's look: its bars, and what its window, its sidebar and its
        /// sidebar over the page are made of - each field a state the scene keeps,
        /// written by its picker, which makes the look the user's own.
        private struct LookColumn: View {
            let title: String
            let dark: Bool
            let appearance: SessionAppearance

            var body: some View {
                let (appearance, dark) = (self.appearance, self.dark)
                let name = title.lowercased()
                let composed = dark ? appearance.$darkComposed : appearance.$lightComposed

                return VStack {
                    SectionTitle(title)

                    // Back to the look this gallery draws on this platform, whatever
                    // it was when the user composed another.
                    Button("The gallery's own") { appearance.wearOwnLook(dark: dark) }
                        .accessibilityIdentifier("appearance.\(name).own")
                        .isEnabled(composed.wrappedValue)

                    SurfacePickers(
                        title: "The bars", label: "Bars", theme: name, part: .bar, composed: composed,
                        material: dark ? appearance.$darkBarsMaterial : appearance.$lightBarsMaterial,
                        color: dark ? appearance.$darkBarsColor : appearance.$lightBarsColor,
                        blur: dark ? appearance.$darkBarsBlur : appearance.$lightBarsBlur)
                    SurfacePickers(
                        title: "The window", label: "Window", theme: name, part: .window, composed: composed,
                        material: dark ? appearance.$darkWindowMaterial : appearance.$lightWindowMaterial,
                        color: dark ? appearance.$darkWindowColor : appearance.$lightWindowColor,
                        blur: dark ? appearance.$darkWindowBlur : appearance.$lightWindowBlur)
                    SurfacePickers(
                        title: "The sidebar", label: "Sidebar", theme: name, part: .sidebar, composed: composed,
                        material: dark ? appearance.$darkSidebarMaterial : appearance.$lightSidebarMaterial,
                        color: dark ? appearance.$darkSidebarColor : appearance.$lightSidebarColor,
                        blur: dark ? appearance.$darkSidebarBlur : appearance.$lightSidebarBlur)
                    SurfacePickers(
                        title: "The sidebar over the page", label: "Overlay", theme: name, part: .sidebarOverlay,
                        composed: composed,
                        material: dark ? appearance.$darkSidebarOverlayMaterial : appearance.$lightSidebarOverlayMaterial,
                        color: dark ? appearance.$darkSidebarOverlayColor : appearance.$lightSidebarOverlayColor,
                        blur: dark ? appearance.$darkSidebarOverlayBlur : appearance.$lightSidebarOverlayBlur)
                }
                .spacing(10)
            }
        }

        /// One surface's choices: what it is made of, in which color, and how thick
        /// a blur - each a state of its own; a choice makes the theme's look the
        /// user's composition.
        private struct SurfacePickers: View {
            let title: String
            let label: String
            let theme: String
            let part: GallerySurface
            let composed: Binding<Bool>
            let material: Binding<SurfaceMaterial>
            let color: Binding<AccentChoice>
            let blur: Binding<Int>

            var body: some View {
                let composed = self.composed
                let made = material.wrappedValue
                let blurs = ["Ultra thin", "Thin", "Regular", "Thick", "Ultra thick"]
                let id = "appearance.\(theme).\(label.lowercased())"

                return VStack {
                    Text(title)
                        .font(.size(12))
                        .textColor(Palette.subtle)
                    Picker(SurfaceMaterial.offered(on: part), selection: material) {
                        $0.name
                    }
                        .accessibilityIdentifier(id)
                        .accessibilityLabel("\(label), \(theme)")
                        .onSelectionChanged { composed.wrappedValue = true }
                    Picker(AccentChoice.allCases, selection: color) {
                        $0.name
                    }
                        .accessibilityIdentifier("\(id)Color")
                        .accessibilityLabel("\(label)'s color, \(theme)")
                        .isEnabled(made.showsColor)
                        .onSelectionChanged { composed.wrappedValue = true }
                    Picker(Array(SurfaceLook.blurs.indices), selection: blur) { blurs[$0] }
                        .accessibilityIdentifier("\(id)Blur")
                        .accessibilityLabel("\(label)'s blur, \(theme)")
                        .isEnabled(made.showsBlur)
                        .onSelectionChanged { composed.wrappedValue = true }
                }
                .spacing(10)
            }
        }
        """#,
        "ApplicationSessionSample": #"""
        // Sources/Samples/Environment/ApplicationSessionSample.swift
        /// The application as it runs - one for the whole process.
        @Environment(\.application) var application

        @State private var wide = false

        static let laws: [MotionLaw] = [.standard, .spring(response: .milliseconds(320), damping: 0.6), .none]

        /// What the picker calls a law.
        static func name(_ law: MotionLaw) -> String {
            switch law {
            case .standard: "Standard"
            case .none: "None"
            default: "Spring"
            }
        }

        var body: some View {
            VStack {
                // `application.motionLaw` and `wide` are read here, so a choice or a
                // press builds this closure.
                DebugInfoLabel()

                Text("Pick None, then open another sample: only what has a motion of its own still travels.")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                // One write for the whole application: every value without a
                // motion of its own takes it.
                Picker(Self.laws, selection: application.$motionLaw, label: Self.name)
                    .alignment(horizontal: .center)

                // No `.motionLaw` here: the panel takes the application's.
                Rectangle()
                    .fill(wide ? Palette.accent : Palette.brand)
                    .width(wide ? 300 : 120)
                    .height(60)
                    .cornerRadius(8)
                    .alignment(horizontal: .center)

                Button("Change") { wide.toggle() }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "Areas": #"""
        // Sources/Samples/Layout/ZStackSample.swift
        @State private var proportional = true
        @State private var rightToLeft = false

        var body: some View {
            VStack {
                // NO BUILD READING HERE. `proportional` is read inside the stack's
                // own braces, and a container describes its children when the
                // differ asks, so the only closure this switch rebuilds is that one.
                ZStack {
                    // No area: the whole room, filled.
                    Surface(Palette.outline)

                    // The panel fills the area it names: the right half of the
                    // room, or 120 by 60 at 16, 16 whatever the room's size.
                    Surface(Color(hex: 0x1E88E5))
                        .area(proportional ? .proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)) : .absolute(Rect(x: 16, y: 16, width: 120, height: 60)))

                    // Its natural size, where its alignments put it.
                    Badge(text: "start", color: Color(hex: 0xE53935))
                        .alignment(horizontal: .start, vertical: .top)

                    Badge(text: "end", color: Color(hex: 0x00897B))
                        .alignment(horizontal: .end, vertical: .bottom)

                    // A badge in the panel's area at its own size, at the area's
                    // top end - right to left, the area and the badge turned.
                    Badge(text: "in the area", color: Color(hex: 0x8E24AA))
                        .area(proportional ? .proportional(Rect(x: 0.5, y: 0, width: 0.5, height: 1)) : .absolute(Rect(x: 16, y: 16, width: 120, height: 60)))
                        .alignment(horizontal: .end, vertical: .top)
                }
                .height(180)
                .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)

                SwitchRow("Proportional area", $proportional)
                    .alignment(horizontal: .center)

                SwitchRow("Right to left", $rightToLeft)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// One labeled badge, so the sample says what is being positioned rather than
        /// how it is drawn.
        private struct Badge: View {
            let text: String
            let color: Color

            var body: some View {
                Text(text)
                    .font(.size(12))
                    .textColor(.white)
                    .background(color)
                    .padding(horizontal: 10, vertical: 6)
            }
        }
        """#,
        "AwaitingEvents": #"""
        // Sources/Samples/State/GateSample.swift
        @State private var count = 0
        @State private var query = ""
        @State private var found = "Nothing searched yet."
        @State private var logging = false
        @State private var logged = 0

        var body: some View {
            VStack {
                // No await: the action runs whole inside the press and names no policy.
                Button("+1 - \(count)") { count += 1 }

                // Search only after typing pauses.
                SearchField($query)
                    .onChanged(query, debounce: .milliseconds(600), policy: .cancelPrevious) { _, text in
                        found = text.isEmpty ? "Nothing searched yet." : "Found 3 for \"\(text)\"."
                    }
                Text(found)
                    .textColor(Palette.accent)

                SwitchRow("Log each change", $logging)
                Text("Changes logged: \(logged)")
                    .textColor(Palette.subtle)
                    // Each change logged beside the others: nothing held back.
                    .onChanged(logging, policy: .runConcurrently) {
                        try await Task.sleep(for: .milliseconds(800))
                        logged += 1
                    }
            }
            .spacing(12)
        }
        """#,
        "BarStrips": #"""
        // Sources/Samples/Layout/ScrollViewSample.swift
        var body: some View {
            Grid {
                barCase(.visible, "scrollIndicator(vertical: .visible)")
                    .gridColumn(0)

                barCase(.never, "scrollIndicator(vertical: .never)")
                    .gridColumn(1)
            }
            .columns(.fill, .fill)
            .columnSpacing(12)
        }

        /// One scroller with the setting that made it named underneath, so the pair
        /// reads as one difference rather than as two scrollers.
        ///
        /// - Parameter visibility: what this half asks for.
        /// - Parameter caption: the words under it.
        private func barCase(_ visibility: ScrollIndicatorVisibility, _ caption: String) -> Grid {
            Grid {
                ScrollView {
                    VStack {
                        ForEach(1...40) { line in
                            Text("Line \(line)")
                                .font(.size(13))
                                .padding(horizontal: 6, vertical: 4)
                        }
                    }
                }
                .scrollIndicator(vertical: visibility)
                .gridRow(0)

                Text(caption)
                    .font(.size(11))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
                    .gridRow(1)
            }
            .rows(.fill, .automatic)
            .rowSpacing(6)
        }
        """#,
        "BatterySample": #"""
        // Sources/Samples/Environment/BatterySample.swift
        /// The device, by its name: nothing is passed anywhere, and the host keeps
        /// its battery current.
        @Environment(\.device) var device

        var body: some View {
            VStack {
                // The battery is read here, so a change the host reports
                // builds this closure - and nothing else on the page.
                DebugInfoLabel()

                Text(device.battery.chargeLevel.map { "\(Int($0 * 100))%" } ?? "the host has not said")
                    .font(.size(34).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text("state · \(device.battery.state)")
                    .font(.size(15))
                Text("source · \(device.battery.powerSource)")
                    .font(.size(15))
                Text("saver · \(device.battery.energySaver)")
                    .font(.size(15))
            }
            .spacing(10)
        }
        """#,
        "BindingReaderSample": #"""
        // Sources/Samples/Driven/BindingReaderSample.swift
        /// The one value this page is about, owned here and handed on to every
        /// child as `$level`. This body never reads it.
        @State private var level = 0.2

        var body: some View {
            VStack {
                // The knob is handed the state: it drags it and sends it, and
                // reads it at no build.
                Knob(level: $level)

                // Two meters on the same state. The first READS the value in its
                // body, so every report rebuilds it; the second CONVERTS it and is
                // never rebuilt.
                ReadingMeter(level: $level)

                ConvertedMeter(level: $level)
            }
            .spacing(18)
        }

        /// The input, handed the parent's state: drags it and sends it.
        private struct Knob: View {
            @Binding var level: Double

            var body: some View {
                VStack {
                    Slider($level)
                        .accessibilityIdentifier("bindingReader.level")
                        .accessibilityLabel("Level")
                        .motionLaw(.eased(.milliseconds(600)), for: $level)

                    HStack {
                        Button("Full") { level = 1 }

                        Button("Empty") { level = 0 }
                    }
                    .spacing(10)
                }
                .spacing(12)
            }
        }

        /// A meter that READS the value: a reader, rebuilt on every report, and it
        /// says so on its own face.
        private struct ReadingMeter: View {
            @Binding var level: Double

            var body: some View {
                // Taken before the container, so it is this view's own reading.
                let count = BuildCount.of(debugInfo())   // this view's own build count

                return VStack {
                    // A GET: this meter is a reader, and every report rebuilds it.
                    ProgressBar(level)
                        .tint(Palette.accent)

                    Text("a bar that reads the value — \(count)")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(8)
            }
        }

        /// A meter handed the same state and CONVERTING it: no reader, never rebuilt,
        /// and it says so too.
        private struct ConvertedMeter: View {
            @Binding var level: Double

            var body: some View {
                let count = BuildCount.of(debugInfo())   // stays at one

                return VStack {
                    // The words are worked out from where `level` is going, as it is
                    // written - handing a conversion on reads nothing here.
                    Text($level.convert { "\(Int(($0 * 100).rounded()))%" })
                        .font(.size(17))

                    Text("a conversion of the same state — \(count)")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(8)
            }
        }
        """#,
        "BoundPropertiesSample": #"""
        // Sources/Samples/Driven/BoundPropertiesSample.swift
        /// A number the host ANIMATES: handed to `font(size:)`, an assignment travels
        /// there under the law declared for the binding, else the application's.
        @State private var size = 18.0   // a number: the host animates it

        /// A color the host animates the same way.
        @State private var tint = Palette.accent   // a color: the same

        /// Which of the two tints is worn - read by handlers alone.
        @State private var warm = true   // which tint: read by a handler alone

        /// A flag the host SETS as it stands.
        @State private var shown = true   // a flag: the host sets it

        /// Words the host writes.
        @State private var hint = "Type here"   // words: the host writes them

        /// What the user types into that field - its own text, which no row here reads.
        @State private var typed = ""

        /// A value the host sets AND reports: the slider is handed `$level`
        /// both ways, and nothing here reads it.
        @State private var level = 0.25   // a value: set and reported

        /// A toggle the host sets and reports - and one row READS it, which is
        /// the one row that renders.
        @State private var on = false   // a toggle: set and reported

        /// A MEMBER: an enum the host sets as it stands. It crosses as the
        /// member's number, which the host resolves.
        @State private var side = HorizontalAlignment.start   // a member: the host sets it

        var body: some View {
            VStack {
                // A CHANNEL. `size = 30` sends the font size there under the
                // application's law - none is declared for `$size` - and the row
                // is never built again.
                row("1 · a number the host animates - font(size: $size)") {
                    Text("The quick brown fox")
                        .font(size: $size)
                    DebugInfoLabel()   // stays at one
                }

                HStack {
                    button("Smaller") { size = max(10, size - 4) }
                    button("Bigger") { size = min(40, size + 4) }
                }
                .spacing(8)
                .alignment(horizontal: .center)

                row("2 · a color the host animates - textColor($tint)") {
                    Text("Tinted words")
                        .font(.size(17))
                        .textColor($tint)
                    DebugInfoLabel()   // stays at one
                }

                button("Swap the tint") {
                    warm.toggle()
                    tint = warm ? Palette.accent : Palette.subtle
                }

                row("3 · a flag the host sets - isVisible($shown)") {
                    Text("Now you see me")
                        .font(.size(15))
                        .isVisible($shown)
                    DebugInfoLabel()
                }

                SwitchRow("Shown", $shown)

                row("4 · words the host writes - placeholder($hint)") {
                    TextField($typed)
                        .accessibilityIdentifier("boundProperties.hint")
                        .accessibilityLabel("A field whose placeholder the host writes")
                        .placeholder($hint)
                    DebugInfoLabel()
                }

                button("Another hint") { hint = hint == "Type here" ? "Your name" : "Type here" }

                row("5 · a value, both ways - Slider($level)") {
                    Slider($level)
                        .accessibilityIdentifier("boundProperties.level")
                        .accessibilityLabel("Level")
                    DebugInfoLabel()
                }

                button("To the middle") { level = 0.5 }

                row("6 · a member the host sets - alignment(horizontal: $side)") {
                    Text("Where am I?")
                        .font(.size(15))
                        .alignment(horizontal: $side)
                    DebugInfoLabel()
                }

                button("Move me along") {
                    side = side == .start ? .center : side == .center ? .end : .start
                }

                row("7 · a toggle, both ways - and a label that reads it") {
                    Toggle($on).kind(.switch)
                        .accessibilityIdentifier("boundProperties.on")
                        .accessibilityLabel("On")
                        .alignment(horizontal: .start)
                    Text(on ? "on" : "off")
                        .font(.size(15))
                    DebugInfoLabel()   // climbs on every flip
                }
            }
            .spacing(10)
        }

        /// One row: a caption, then the content in a stack of its own, so the
        /// reading taken inside the content is that stack's alone.
        private func row<Content: Views>(_ caption: String, @ViewBuilder _ content: @escaping () -> Content) -> some View {
            ZStack {
                VStack {
                    Text(caption)
                        .font(.size(11))
                        .textColor(Palette.subtle)

                    VStack(content: content)
                        .spacing(4)
                }
                .spacing(6)
            }
            .style(.card)
            .padding(10)
            .shape(.roundedRectangle(8))
            .stroke(Palette.outline)
        }

        /// One of the buttons, all of which look the same.
        private func button(_ caption: String, _ act: @escaping @MainActor () throws -> Void) -> Button {
            Button(caption, action: act)
        }
        """#,
        "BrushSample": #"""
        // Sources/Samples/Shapes/BrushSample.swift
        @State private var end = 0

        /// The two stops the linear gradients here run between.
        private static let stops = [
            GradientStop(Palette.brand, 0),
            GradientStop(.steelBlue, 1),
        ]

        /// Across, down, and corner to corner - the three the button cycles.
        private static let ends: [(point: Point, name: String)] = [
            (Point(x: 1, y: 0), "Point(x: 1, y: 0)"),
            (Point(x: 0, y: 1), "Point(x: 0, y: 1)"),
            (Point(x: 1, y: 1), "Point(x: 1, y: 1)"),
        ]

        var body: some View {
            VStack {
                // The gradient's end is read here, so moving it builds this closure.
                DebugInfoLabel()

                SectionTitle("Along a line")

                Rectangle()
                    .fill(.linearGradient(Self.stops, from: Point(x: 0, y: 0), to: Self.ends[end].point))
                    .cornerRadius(12)
                    .contentMode(.stretch)   // fills the room, proportions and all
                    .height(80)

                Button("to: \(Self.ends[end].name)") { end = (end + 1) % Self.ends.count }
                    .alignment(horizontal: .center)

                SectionTitle("Out from a point")

                Ellipse()
                    .fill(.radialGradient(
                        [GradientStop(.white, 0), GradientStop(.steelBlue, 1)],
                        center: Point(x: 0.35, y: 0.3),
                        radius: 0.75))
                    .width(96)
                    .height(96)
                    .alignment(horizontal: .center)

                SectionTitle("On a stroke and a background")

                ZStack {
                    Text("A stroke is a brush too")
                        .font(.size(14))
                        .padding(horizontal: 16, vertical: 10)
                }
                .style(.card)
                .lineWidth(4)
                .shape(.roundedRectangle(10))
                .stroke(.linearGradient(Self.stops, from: Point(x: 0, y: 0), to: Point(x: 1, y: 0)))

                // Not a shape at all: `.background` takes a brush, so any view can
                // carry one.
                VStack {
                    Text("A whole stack, behind a gradient")
                        .font(.size(14))
                        .textColor(Palette.onAccent)
                        .textAlignment(horizontal: .center)
                }
                .padding(16)
                .background(.linearGradient(Self.stops, from: Point(x: 0, y: 0), to: Point(x: 1, y: 1)))
            }
            .spacing(12)
        }
        """#,
        "BuilderSample": #"""
        // Sources/Samples/Fundamentals/BuilderSample.swift
        @State private var signedIn = false
        @State private var note = ""
        @State private var editing = false
        @State private var chosen = 2

        var body: some View {
            VStack {
                // The conditions and the choice are all read here, so THIS is
                // the closure a flip or a pick builds again.
                DebugInfoLabel()

                Toggle("Signed in", isOn: $signedIn).kind(.switch)
                    .accessibilityIdentifier("builder.signedIn")

                // An `if` with no `else`. The TextField below it is child 2 in one
                // state and child 3 in the other - and it is the same control
                // either way, so what has been typed in it survives the toggle.
                if signedIn {
                    Text("Signed in")
                        .font(.weight(.bold))
                }

                TextField($note)
                    .accessibilityIdentifier("builder.note")
                    .accessibilityLabel("Note")
                    .placeholder("Type here, then flip the switch")

                // Two branches are two elements, even though both are TextFields:
                // switching REPLACES the control rather than editing it, which is
                // what the author wrote.
                if editing {
                    TextField("name")
                        .accessibilityIdentifier("builder.name")
                        .accessibilityLabel("Name")
                        .placeholder("name")
                } else {
                    TextField("nickname")
                        .accessibilityIdentifier("builder.nickname")
                        .accessibilityLabel("Nickname")
                        .placeholder("nickname")
                }

                SwitchRow("Editing", $editing)
                    .alignment(horizontal: .start)

                // A ForEach whose row changes its KIND with the choice. The
                // row's identity is its ITEM, so moving the choice touches two
                // rows - each replaced for its new kind - and leaves the other
                // three alone.
                ForEach(0..<5) { turn in
                    if turn == chosen {
                        Text("turn \(turn) - chosen")
                            .font(.weight(.bold))
                            .textColor(Palette.accent)
                    } else {
                        Button("turn \(turn)") { chosen = turn }
                            .alignment(horizontal: .start)
                    }
                }

            }
            .spacing(12)
        }
        """#,
        "ButtonMenuSample": #"""
        // Sources/Samples/BasicInput/ButtonMenuSample.swift
        @State private var last = "nothing yet"
        @State private var showsArrow = true
        @State private var platformStyle = false
        @State private var snap = false
        @State private var exports = true

        @MenuBuilder private func fileCommands() -> MenuEntries {
            Button("Rename") { last = "Renamed" }
            Button("Delete") { last = "Deleted" }
        }

        var body: some View {
            // The platform's own buttons, or the gallery's every button wears.
            let style: StyleKey<Button>? = platformStyle ? .platform : nil

            return VStack {
                Text("Open Share, then choose Send to see its additional actions.")
                    .font(.size(14))

                HStack {
                    Menu("Share") {
                        Button("Send") { last = "Sent" }
                            .menu {
                                // A menu's entry shows its label's picture where the platform's menus have pictures.
                                Button {
                                    last = "Share by mail"
                                } label: {
                                    Label("Mail", icon: .mail)
                                }
                                Button("Message") { last = "Share by message" }
                            }
                            .contextMenu {
                                Button("Pin to the bar") { last = "Share pinned" }
                            }
                        Button("Copy link") { last = "Link copied" }
                    }
                    .style(style)

                    Button("Save") { last = "Saved" }
                        .style(style)
                        .menu {
                            Button("Save as…") { last = "Saved as" }
                            Button("Save a copy") { last = "Saved a copy" }
                        }

                    Button("Open") { last = "Opened" }
                        .style(style)
                        .contextMenu {
                            Button("Report.txt") { last = "Opened Report.txt" }
                            Button("Notes.txt") { last = "Opened Notes.txt" }
                        }
                }
                .spacing(12)

                HStack {
                    // A split beside its own context menu, enabled as the switch says.
                    Button("Export") { last = "Exported" }
                        .style(style)
                        .menu { Button("As PDF") { last = "Exported as PDF" } }
                        .contextMenu { Button("Copy") { last = "Copied" } }
                        .isEnabled($exports)
                        .alignment(vertical: .center)

                    Toggle("Export", isOn: $exports).kind(.switch)
                        .accessibilityIdentifier("switch.export")
                        .alignment(vertical: .center)
                }
                .spacing(12)

                HStack {
                    Menu("View") {
                        Toggle("Snap", isOn: $snap)
                        Separator()
                        fileCommands()
                    }
                    .style(style)
                    .alignment(vertical: .center)

                    Menu {
                        fileCommands()
                    } label: {
                        Label("More", icon: .more)
                    }
                    .shows(.iconOnly)
                    .style(style)
                    .showsMenuArrow(showsArrow)
                    .alignment(vertical: .center)

                    Toggle($showsArrow).kind(.switch)
                        .accessibilityLabel("Arrow")
                        .alignment(vertical: .center)

                    Text("Arrow")
                        .alignment(vertical: .center)
                }
                .spacing(12)
                .wraps(true)

                Toggle("Platform style", isOn: $platformStyle).kind(.switch)

                Text("Last: \(last)")
                    .font(.size(14))
            }
            .spacing(16)
        }
        """#,
        "ButtonRoleSample": #"""
        // Sources/Samples/BasicInput/ButtonRoleSample.swift
        @State private var name = ""
        @State private var last = "nothing yet"
        @State private var platformStyle = false
        @State private var saveIsMain = true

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
        """#,
        "ButtonRow": #"""
        // Sources/Samples/Layout/GridSample.swift
        @State private var second = true

        var body: some View {
            VStack {
                // Two columns of one share each. Alone, the first button spans
                // both and asks its width of them, so its row stays a button tall.
                Grid {
                    Button("Details") {}
                        .gridColumnSpan(second ? 1 : 2)

                    if second {
                        Button("Undo") {}
                            .gridColumn(1)
                    }
                }
                .columns(.fill, .fill)
                .columnSpacing(10)

                SwitchRow("Second button", $second)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ButtonSample": #"""
        // Sources/Samples/BasicInput/ButtonSample.swift
        @State private var counter = 0
        @State private var wraps = true

        var body: some View {
            VStack {
                // The count is read here, so a click builds this closure again.
                DebugInfoLabel()

                Button("Increment") { counter += 1 }
                    .alignment(horizontal: .center)

                Text("Clicked \(counter) time(s)")
                    .textAlignment(horizontal: .center)

                // Words with a picture: the button's label.
                Button {
                    counter += 1
                } label: {
                    Label("Add one", icon: .add)
                }
                .alignment(horizontal: .center)

                Button("Outlined") { counter += 1 }
                    .background(.transparent)
                    .textColor(Palette.accent)
                    .stroke(Palette.accent)
                    .lineWidth(1)
                    .shape(.capsule)
                    .padding(horizontal: 20, vertical: 10)
                    .alignment(horizontal: .center)

                Button("Disabled") { counter += 1 }
                    .isEnabled(false)
                    .alignment(horizontal: .center)

                Toggle("Wrap the long words", isOn: $wraps).kind(.switch)
                    .alignment(horizontal: .center)

                // Wrapped, the words stand on as many lines as the width leaves them; else they are cut short.
                Button("Words enough to stand on more than one line") { counter += 1 }
                    .lineBreak(wraps ? .wordWrap : .tailTruncation)
                    .width(180)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "CarouselViewSample": #"""
        // Sources/Samples/Collections/CarouselViewSample.swift
        /// Every card the carousel can hold - the carousel's groups, each its name
        /// and its picture as the home page shows it - dealt in this order.
        static let all: [Card] = [
            Card(name: "Fundamentals", art: "cat_fundamentals.png"),
            Card(name: "Driven values", art: "cat_driven.png"),
            Card(name: "Using state", art: "cat_state.png"),
            Card(name: "Animation", art: "cat_animation.png"),
            Card(name: "Controls", art: "cat_basicinput.png"),
            Card(name: "Text & typing", art: "cat_text.png"),
            Card(name: "Layout", art: "cat_layout.png"),
            Card(name: "Styles", art: "cat_styles.png"),
            Card(name: "Shapes", art: "cat_shapes.png"),
            Card(name: "Items and Cards", art: "cat_collections.png"),
            Card(name: "Gestures", art: "cat_gestures.png"),
            Card(name: "Media", art: "cat_media.png"),
        ]

        /// One card's face.
        struct Card: Hashable {
            let name: String
            let art: ImageSource
        }

        /// The four shapes, as the picker offers them.
        enum Shape: CaseIterable, Hashable {
            case wheel, fan, row, deck

            var layout: CarouselLayout {
                switch self {
                case .wheel: .wheel
                case .fan: .fan
                case .row: .row
                case .deck: .deck
                }
            }

            var title: String {
                switch self {
                case .wheel: "Wheel"
                case .fan: "Fan"
                case .row: "Row"
                case .deck: "Deck"
                }
            }
        }

        @State private var cards = Array(Self.all.prefix(7))
        @State private var shape = Shape.wheel
        @State private var shown = 0
        @State private var shaded = true
        @State private var rightToLeft = false
        @State private var opened = "tap one"
        @State private var moves = 0

        var body: some View {
            // A GRID rather than a stack: the board takes whatever room is left
            // over, which a stack cannot give a child - and a carousel wants it all.
            Grid {
                Grid {
                    Rectangle()
                        .fill(Palette.raised)
                        .cornerRadius(14)

                    // THE WHOLE CONTROL: the run made below - one card per item, each
                    // named by its name - and one word for the shape they stand in.
                    carousel
                        .layout(shape.layout)
                        .position($shown)
                        .onItemActivated { name in opened = "opened \(name)" }
                        // Another card in the middle, swiped or assigned.
                        .onPositionChanged { _ in moves += 1 }
                }
                // RIGHT TO LEFT the cards stand in the mirror, as a row of views
                // does, and the swipe that moves them on goes the other way.
                .layoutDirection(rightToLeft ? .rightToLeft : .inherited)
                .gridRow(0)
                // The cards stay ON the board: one mid-crossing between two shapes,
                // or turned far out in a small room, is cut at the board's edge
                // rather than painted over the page.
                .clipsContent(true)

                // A LIVE READING: the position binding is written as the run
                // moves - and the dots read the SAME state, which is the whole of
                // how the two controls are joined.
                VStack {
                    // INSIDE these braces, because that is where `shown`, `opened`
                    // and `moves` are read - the dots and the caption are written
                    // from them - so a swipe builds this closure as each card comes
                    // to the middle, not on every frame of the movement.
                    DebugInfoLabel()

                    PositionDots(count: cards.count, position: shown)
                        .dotColor(Palette.outline)
                        .currentDotColor(Palette.accent)
                        .alignment(horizontal: .center)

                    Text("\(cards[front].name) · card \(shown + 1) of \(cards.count) · \(opened) · moved \(moves)")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(6)
                .gridRow(1)

                HStack {
                    // A CARD JOINS AT THE END, or comes in at the front, fading in
                    // where the shape puts it; the front card leaves at once and
                    // the others close up.
                    Button("Add") {
                        if let next { cards.append(next) }
                    }

                    Button("Insert") {
                        if let next { cards.insert(next, at: front) }
                    }

                    Button("Remove") {
                        guard cards.count > 1 else { return }
                        cards.remove(at: front)
                        // The last card gone, the one before it comes to the front.
                        shown = min(shown, cards.count - 1)
                    }
                }
                .spacing(8)
                .alignment(horizontal: .center)
                .gridRow(2)

                HStack {
                    Button("Back") { shown -= 1 }
                        .isEnabled(shown > 0)

                    Button("Next") { shown += 1 }
                        .isEnabled(shown < cards.count - 1)
                }
                .spacing(8)
                .alignment(horizontal: .center)
                .gridRow(3)

                HStack {
                    // THE SHAPE, one word: the cards travel to the new one.
                    Picker(Shape.allCases, selection: $shape) { $0.title }
                        .alignment(vertical: .center)

                    SwitchRow("Shaded", $shaded)

                    SwitchRow("Right to left", $rightToLeft)
                }
                .spacing(16)
                .wraps(true)
                .alignment(horizontal: .center)
                .gridRow(4)
            }
            .rows(.fill, .automatic, .automatic, .automatic, .automatic)
            .rowSpacing(8)
        }

        /// The next card not in the carousel, if any is left.
        private var next: Card? {
            Self.all.first { !cards.contains($0) }
        }

        /// Where the card in front stands among the cards.
        private var front: Int {
            min(max(shown, 0), cards.count - 1)
        }

        /// The run, either way the switch is set - and the two are worth watching
        /// side by side. SHADED, a card going away is darkened by a view drawn
        /// over it and keeps a quarter of its fade, so what is under it stays
        /// mostly hidden; FADED, the same card goes transparent and the card
        /// behind it shows through, which on a wheel is the next card rather than
        /// the board.
        ///
        /// The shade wears the card's own corners, and that is why it is the
        /// application's to give: nothing in the library knows what shape a card
        /// has.
        private var carousel: CarouselView<[Card], String> {
            let run = CarouselView(cards, id: \.name) { card in
                // A picture and its name. Where the card stands and which way
                // it faces is the SHAPE's, and this knows nothing about it.
                face(card)
            }

            guard shaded else { return run }

            // THE FAR CARDS DARKEN RATHER THAN FADE. A faded card shows
            // whatever is behind it, which on a wheel is the next card - so
            // depth is a shade drawn OVER the card. It wears the card's own
            // corners, which is why the view is the application's to give.
            // A quarter of the fade is left beside it, unless `.fade(_:)` says
            // otherwise.
            return run.shade {
                Rectangle()
                    .fill(Color(hex: 0x000000))
                    .cornerRadius(16)
            }
        }

        /// One card's face - a picture and its name, and nothing at all about where
        /// the card is or which way it faces. That is the carousel's, and keeping
        /// the two apart is what lets one run of cards wear four shapes.
        private func face(_ card: Card) -> some View {
            ZStack {
                Grid {
                    Image(card.art)
                        .contentMode(.fill)

                    Text(card.name)
                        .font(.size(18).weight(.bold))
                        .textColor(Palette.onBrand)
                        .lineBreak(.tailTruncation)
                        .padding(horizontal: 12, vertical: 10)
                        .background(Color(hex: 0x000000, opacity: 0.7))
                        .alignment(vertical: .bottom)
                }
                .clipsContent(true)
            }
            .style(.card)
            .lineWidth(0)
            .shape(.roundedRectangle(16))
        }
        """#,
        "ChangeAwaited": #"""
        // Sources/Samples/Animation/MotionLawSample.swift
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
        """#,
        "ChangesAcrossBranches": #"""
        // Sources/Samples/State/OnChangedSample.swift
        @State private var signedIn = false
        @State private var changes = 0

        var body: some View {
            VStack {
                Toggle("Signed in", isOn: $signedIn).kind(.switch)
                    .accessibilityIdentifier("onChanged.signedIn")

                // Written on the scope holding the `if/else`: it watches whichever
                // branch shows. The scope adds no view of its own.
                ViewScope {
                    if signedIn {
                        Text("Signed in")
                            .font(.weight(.bold))
                    } else {
                        Button("Sign in") { signedIn = true }
                    }
                }
                .alignment(horizontal: .center)
                .onChanged(signedIn) { changes += 1 }

                Text("Changed \(changes) times")
                    .accessibilityIdentifier("onChanged.changes")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ChangingDeckSample": #"""
        // Sources/Samples/CustomLayout/ChangingDeckSample.swift
        /// One card: its name, which is its identity, its color and its icon.
        struct Card: Hashable {
            let name: String
            let color: Color
            let icon: ImageSource
        }

        /// Every card the deck can hold, dealt in this order.
        static let all = [
            Card(name: "Mural", color: Color(hex: 0x7C3AED), icon: .star),
            Card(name: "Nebula", color: Color(hex: 0x2563EB), icon: .heart),
            Card(name: "Ridge", color: Color(hex: 0x0D9488), icon: .home),
            Card(name: "Bloom", color: Color(hex: 0xD97706), icon: .calendar),
            Card(name: "Tide", color: Color(hex: 0xDB2777), icon: .mail),
            Card(name: "Prism", color: Color(hex: 0x4F46E5), icon: .settings),
            Card(name: "Grove", color: Color(hex: 0x16A34A), icon: .person),
            Card(name: "Ember", color: Color(hex: 0xDC2626), icon: .play),
        ]

        /// The cards in the deck, in order.
        @State private var cards = Array(Self.all.prefix(4))

        /// Which card is at the front - handed on with `$`, never read in the body.
        @State private var turn = 1.0

        /// Whether the cards fan out or stand in a pile: read in the body, so a
        /// change is a new description of the layout, and so is the hand's unit.
        @State private var spread = false

        /// Whether moving between cards is slow, and whether the cards reaching
        /// new places bounce: two motions, each switched alone.
        @State private var slowTurn = false
        @State private var bouncy = false

        var body: some View {
            Grid {
                Grid {
                    deck
                }
                .gridRow(0)
                .clipsContent(true)

                HStack {
                    // A CARD JOINS AT THE END: it fades in where the arithmetic
                    // puts it, and the others make room.
                    Button("Add") {
                        if let next { cards.append(next) }
                    }

                    // A CARD COMES IN AT THE FRONT: it fades in where the front
                    // card stood, and the others move aside - the parameters stay
                    // where they were, so the new card is the one at the front.
                    Button("Insert") {
                        if let next { cards.insert(next, at: min(front, cards.count)) }
                    }

                    // THE FRONT CARD LEAVES: at once, the others closing up, and
                    // the card behind it comes to the front.
                    Button("Remove") { try remove(cards[front].name) }
                }
                .spacing(8)
                .alignment(horizontal: .center)
                .gridRow(1)

                HStack {
                    // A NEW ORDER: each card slides from where it stood.
                    Button("Reverse") { cards.reverse() }
                        .alignment(vertical: .center)

                    SwitchRow("Spread", $spread)
                }
                .spacing(16)
                .alignment(horizontal: .center)
                .gridRow(2)

                // Each switch changes one motion: the turn between cards, or the
                // cards reaching new places - the other stays as it was.
                HStack {
                    SwitchRow("Slow turn", $slowTurn)
                    SwitchRow("Bouncy cards", $bouncy)
                }
                .spacing(16)
                .alignment(horizontal: .center)
                .gridRow(3)
            }
            .rows(.fill, .automatic, .automatic, .automatic)
            .rowSpacing(10)
            // THE TURN'S LAW, declared for its state: switched, it moves the
            // next turn that way.
            .motionLaw(.eased(.milliseconds(slowTurn ? 1600 : 400)), for: $turn)
        }

        /// The next card not in the deck, if any is left.
        private var next: Card? {
            Self.all.first { !cards.contains($0) }
        }

        /// Where the card at the front stands among the cards.
        private var front: Int {
            min(max(Int(turn.rounded()), 0), cards.count - 1)
        }

        /// The card `name` leaves the deck, the others closing up: one before the front
        /// card keeps that card in front; the front card's place goes to the one
        /// behind it - where it was the last, the parameters travel to the one before.
        private func remove(_ name: String) throws {
            guard cards.count > 1, let leaving = cards.firstIndex(where: { $0.name == name }) else { return }
            let shown = front
            cards.remove(at: leaving)
            if leaving < shown {
                // The card in front stays in front: the run is put a card back at once.
                let place = Double(shown - 1)
                guard let channel = $turn.motionChannel else { return turn = place }
                try channel.move(to: place, .none)
            } else {
                turn = Double(min(shown, cards.count - 1))
            }
        }

        /// The cards, placed around the one at the front.
        private var deck: some View {
            // Read here, in the body: a change of it describes the layout anew,
            // and every card travels from where it was to its new place.
            let fanned = spread
            let count = cards.count

            return Layout(cards, id: \.name, parameters: $turn) { card in
                face(card, large: !fanned)
            } placements: { context, turn, segmentStart in
                (0..<count).map { fanned ? fan($0, turn, context.bounds) : pile($0, turn, segmentStart, context.bounds) }
            }
            // A SEGMENT A CARD: a card setting out is told which card the run
            // set out from.
            .axis(range: 0...Double(max(count - 1, 0)), segments: .every(1))
            // The pile is swiped a card at a time, the fan moved through.
            .interaction(
                .value(
                    $turn,
                    gesture: fanned ? .translation(.horizontal, unit: .frontItem) : .swipe(.horizontal, unit: .frontItem))
                    .reversed(true)
                    .range(0...Double(max(count - 1, 0)))
                    .snaps(.every(1))
                    .release(.projected(.eased(.milliseconds(400)))))
            // A CARD PULLED UP is the hand's alone - each face says its own drag:
            // let go far enough, it flies out of the deck and leaves it; short
            // of that, it goes back.
            .onItemDismissed { name in try remove(name) }
            // THE TURN'S LAW, DECLARED FOR `$turn`, DRIVES MOVING BETWEEN CARDS;
            // `.layoutBodies` THE CARDS reaching their new places after a card
            // joins, leaves or the order changes.
            .layoutBodies(.onChange(response: .milliseconds(bouncy ? 600 : 300), damping: bouncy ? 0.4 : 1))
        }

        /// Where one card stands in the fan: along an arc and turned with it, the
        /// front card in the middle.
        private func fan(_ index: Int, _ turn: Double, _ room: Rect) -> Placement {
            let step = Double(index) - turn
            let width = min(room.width * 0.3, room.height * 0.55, 140)
            let height = width * 1.4

            return Placement(
                Rect(x: room.width / 2 - width / 2 + step * width * 0.62,
                     y: room.height / 2 - height / 2 + abs(step) * width * 0.1, width: width, height: height),
                transform: .rotate(step * 8).scale(1 - min(abs(step), 3) * 0.05),
                zIndex: 100 - Int(min(abs(step), 9) * 10))
        }

        /// Where one card stands in the pile: the front card large and straight in
        /// the middle, the others peeking out either side - those passed on the
        /// left, those to come on the right - tilted and smaller the farther they
        /// are. The card the run set out from goes out the way it goes, under the
        /// finger, until it stands beside the pile, then tucks under the new front
        /// card.
        private func pile(_ index: Int, _ turn: Double, _ segmentStart: Double, _ room: Rect) -> Placement {
            let step = Double(index) - turn
            let width = min(room.width * 0.62, room.height * 0.75 / 1.33, 320)
            let height = width * 1.33
            let side: Double = step < 0 ? -1 : 1
            let behind = min(abs(step), 4)

            // Out over most of a card - nought to one - then back under at once.
            let leaving = Double(index) == segmentStart && abs(step) < 1
            let outward = abs(step) < 0.8
            let out = leaving ? (outward ? abs(step) / 0.8 : (1 - abs(step)) / 0.2) : 0

            return Placement(
                Rect(x: room.width / 2 - width / 2 + side * (behind * 14 + out * width * 1.05),
                     y: room.height / 2 - height / 2 + behind * 3, width: width, height: height),
                transform: .rotate(side * (behind * 2.5 + out * 12)).scale(1 - behind * 0.03),
                opacity: min(max(5 - abs(step), 0), 1),
                zIndex: leaving && outward ? 200 : Int(100 - behind * 10))
        }

        /// One card's face: its color, its icon on a light disc and its name -
        /// the icon in the platform's own color, which shows on the disc in a
        /// light theme and a dark one alike - larger on the pile's larger cards.
        private func face(_ card: Card, large: Bool) -> some View {
            let disc = large ? 88.0 : 56.0
            return ZStack {
                Rectangle()
                    .fill(card.color)
                    .cornerRadius(20)

                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.white)
                            .cornerRadius(disc / 2)
                            .opacity(0.3)

                        Image(card.icon)
                            .width(disc * 0.55)
                            .height(disc * 0.55)
                            .alignment(horizontal: .center, vertical: .center)
                    }
                    .width(disc)
                    .height(disc)
                    .alignment(horizontal: .center)

                    Text(card.name)
                        .font(.size(large ? 21 : 18).weight(.bold))
                        .textColor(Palette.onBrand)
                        .alignment(horizontal: .center)
                }
                .spacing(10)
                .alignment(vertical: .center)
            }
            // THE HAND TAKES THE CARD ITSELF where its first move goes up or down;
            // a first move sideways turns the deck. Thrown 120 points up, the
            // card is dismissed: the deck is told, and removes it.
            .interaction(.drag(.vertical, begins: .directional).dismissal(directions: .up, threshold: 120))
        }
        """#,
        "ClipboardSample": #"""
        // Sources/Samples/Navigation/ClipboardSample.swift
        @Environment(\.application) private var application
        @State private var words = "Copy me somewhere"
        @State private var answer = "nothing copied or pasted yet"

        var body: some View {
            VStack {
                TextField($words)
                    .accessibilityIdentifier("clipboard.words")
                    .accessibilityLabel("Words to copy")

                Button("Copy", policy: .ignoreWhileRunning, action: copy)
                    .accessibilityIdentifier("clipboard.copy")

                // What another application copied pastes here too; nil is an empty clipboard.
                Button("Paste", policy: .ignoreWhileRunning, action: paste)
                    .accessibilityIdentifier("clipboard.paste")

                Text(answer)
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
            }
            .spacing(10)
        }

        private func copy() async throws {
            try await application.clipboard.write(words)
            answer = "copied"
        }

        private func paste() async throws {
            guard let pasted = try await application.clipboard.read() else { return answer = "the clipboard is empty" }
            words = pasted
            answer = "pasted"
        }
        """#,
        "ColorPickerSample": #"""
        // Sources/Samples/BasicInput/ColorPickerSample.swift
        @State private var tint = Color.steelBlue
        @State private var seeThrough = false
        @State private var changes = 0

        var body: some View {
            VStack {
                ColorPicker($tint)
                    .choosesOpacity(seeThrough)
                    .accessibilityLabel("Tint")
                    .alignment(horizontal: .center)
                    .onColorChanged { _ in changes += 1 }

                // The swatch wears the same state: the color chosen reaches it
                // with no render of this view. The count below is what renders
                // it, once for each change the user makes.
                Rectangle()
                    .fill($tint)
                    .cornerRadius(12)
                    .height(80)

                Text("Changed \(changes) time\(changes == 1 ? "" : "s")")
                    .font(.size(14))
                    .textAlignment(horizontal: .center)

                SwitchRow("Chooses opacity", $seeThrough)

                // A color the program writes is shown, and heard by nobody: the
                // count stays where it is.
                Button("Back to steel blue") { tint = .steelBlue }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ColumnsFromData": #"""
        // Sources/Samples/Layout/GridSample.swift
        @State private var showsEmail = false

        /// The fields the table shows, in order: the list the columns are read from.
        var fields: [(title: String, value: String, width: Double)] {
            [("Name", "Ada", 80), ("City", "Kraków", 70)] + (showsEmail ? [("Email", "ada@example.com", 120)] : [])
        }

        var body: some View {
            VStack {
                Grid {
                    // The titles in the first row, the values under them.
                    ForEach(Array(fields.enumerated()), id: \.element.title) { column, field in
                        Text(field.title)
                            .font(.size(12).weight(.bold))
                            .gridColumn(column)
                    }
                    ForEach(Array(fields.enumerated()), id: \.element.value) { column, field in
                        Text(field.value)
                            .font(.size(12))
                            .gridRow(1)
                            .gridColumn(column)
                    }
                }
                .columns(fields.map { .fixed($0.width) })
                .rowSpacing(6)
                .columnSpacing(10)
                .alignment(horizontal: .center)

                SwitchRow("Email column", $showsEmail)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "CommonBoardSample": #"""
        // Sources/Samples/CustomLayout/CommonBoardSample.swift
        /// One card: its name, which is its identity, and its color.
        struct Card: Hashable {
            let name: String
            let color: Color
        }

        static let all = [
            Card(name: "Mural", color: Color(hex: 0x7C3AED)),
            Card(name: "Nebula", color: Color(hex: 0x2563EB)),
            Card(name: "Ridge", color: Color(hex: 0x0D9488)),
            Card(name: "Bloom", color: Color(hex: 0xD97706)),
            Card(name: "Tide", color: Color(hex: 0xDB2777)),
            Card(name: "Grove", color: Color(hex: 0x16A34A)),
        ]

        /// The cards on the board, in order, and those closed, the last closed last.
        @State private var cards = Self.all
        @State private var closed: [Card] = []

        /// Which card is in front - its law is the state's own, and the hand's.
        @State private var turn = 0.0

        /// Whether the cards stand as a grid, the card opened, and the board's
        /// name, an ordinary field beside it all.
        @State private var asGrid = false
        @State private var opened: Card?
        @State private var name = "My board"

        /// What was done last, and how what it started ended.
        @State private var said = "Throw the cards"

        /// The handle of THE BOARD the changes are made on: what holds the card
        /// and its detail.
        @State private var board = Control<ZStack>()

        var body: some View {
            Grid {
                // AN ORDINARY FIELD beside the board: what is typed, and the
                // cursor, stay through every change below.
                TextField($name)
                    .accessibilityIdentifier("board.name")

                // THE BOARD TAKES THE ROOM THAT IS LEFT, on a phone as on a desktop.
                ZStack {
                    if let opened {
                        // Pulled down, it goes back as Back takes it.
                        BoardDetail(card: opened) {
                            self.opened = nil
                            said = "Back from \(opened.name)"
                        }
                    } else {
                        deck
                    }
                }
                .control(board)
                .gridRow(1)

                VStack {
                    // WHAT WAITS FOR A CHANGE STANDS OUTSIDE IT: a view the change
                    // takes away - a card opened, the detail closed - takes with it
                    // every run it began, and a wait in it would never be answered.
                    HStack {
                        Button("Open", policy: .runConcurrently, action: openFront)
                            .accessibilityIdentifier("board.open")

                        Button("Back", policy: .runConcurrently, action: back)
                            .accessibilityIdentifier("board.back")

                        Button("Close", policy: .runConcurrently, action: closeFront)
                            .accessibilityIdentifier("board.close")

                        // UNDO: the card last closed joins the board again where it stood.
                        Button("Undo", policy: .runConcurrently, action: undo)
                            .accessibilityIdentifier("board.undo")
                    }
                    .spacing(8)
                    .wraps(true)
                    .lineSpacing(8)
                    .lineAlignment(.center)
                    .alignment(horizontal: .center)

                    // THE LAYOUT CHANGES: the same cards, another arithmetic - each
                    // travels from where it stood.
                    SwitchRow("As a grid", $asGrid)
                        .accessibilityIdentifier("board.grid")

                    // A SCROLLER OF THE PLATFORM'S OWN beside the hand: the cards
                    // closed, any of them brought back by a press.
                    ScrollView {
                        HStack {
                            ForEach(closed, id: \.name) { card in
                                // The button leaves with its card: it waits for nothing.
                                Button(card.name) { bringBackSaying(card) }
                                    .accessibilityIdentifier("board.closed.\(card.name)")
                            }
                        }
                        .spacing(8)
                    }
                    .orientations(.horizontal)
                    .height(44)
                    .accessibilityIdentifier("board.closed")

                    // Where a throw or the hand settles: the card the turn is bound for.
                    Text("In front · \(front?.name ?? "none")")
                        .accessibilityIdentifier("board.front")
                        .textAlignment(horizontal: .center)

                    Text(said)
                        .accessibilityIdentifier("board.said")
                        .textAlignment(horizontal: .center)
                }
                .spacing(12)
                .gridRow(2)
            }
            .rows(.automatic, .fill, .automatic)
            .rowSpacing(12)
            // THE LAW `turn` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.spring(response: .milliseconds(420), damping: 0.82), for: $turn)
        }

        /// The cards, placed as a deck around the one in front or as a grid.
        private var deck: some View {
            let (count, grid) = (cards.count, asGrid)
            return Layout(cards, id: \.name, parameters: $turn) { card in
                BoardCard(card: card) {
                    opened = card
                    said = "Opened \(card.name)"
                }
            } placements: { context, turn in
                (0..<count).map { grid ? Self.cell($0, context.bounds) : Self.place($0, turn, context.bounds) }
            }
            // GRAB, THROW, GRAB AGAIN: the hand turns the deck, and a throw is
            // carried on and settles on a card. As a grid, the hand has nothing to turn.
            .interaction(grid ? nil :
                .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true)
                    .range(0...Double(max(count - 1, 0)))
                    .snaps(.every(1))
                    .release(.projected(.spring(response: .milliseconds(420), damping: 0.82))))
            // HELD STILL, A CARD IS THE HAND'S: the card under it gives it its place.
            .onItemDragUpdated { drag in
                switch drag.phase {
                case .ended, .cancelled:
                    said = "Moved \(drag.id)"
                case .changed:
                    if let over = drag.over, let place = cards.firstIndex(where: { $0.name == over }) {
                        move(drag.id, to: place)
                    }
                default:
                    break
                }
            }
            // The cards reaching new places - a move, a card closed or come back,
            // the grid - travel on a spring of their own.
            .layoutBodies(.onChange(response: .milliseconds(360), damping: 0.8))
            .accessibilityIdentifier("board.deck")
        }

        /// The card opened, large: it grows from the card it was. Pulled down, it
        /// follows the hand, smaller the farther; let go far enough, or thrown
        /// down, it goes back into its card from where the hand left it; let go
        /// sooner, it stands again.
        struct BoardDetail: View {
            let card: Card
            let close: @MainActor @Sendable () -> Void

            /// Where the hand draws the detail: moved down, and smaller.
            @State private var down = 0.0
            @State private var size = 1.0

            var body: some View {
                Grid {
                    Rectangle()
                        .fill(card.color)
                        .cornerRadius(16)
                        // THE CARD'S TRANSITION ID: the detail and its card are drawn as one.
                        .transitionID(card.name)
                        // Slow enough to see the way.
                        .motionLaw(.eased(.milliseconds(600), curve: .sineInOut))
                        .onPanUpdated { pan in try pulled(pan) }
                        .accessibilityIdentifier("board.detail")

                    // ITS NAME comes in as the card grows; going back, it stays
                    // where it stands and fades as the card leaves.
                    Text(card.name)
                        .font(.size(20).weight(.semibold))
                        .alignment(horizontal: .center)
                        .transition(Transition(enter: .opacity, exit: .identity).initialAppearance(true))
                        .motionLaw(.eased(.milliseconds(600), curve: .sineInOut))
                        .gridRow(1)
                }
                .rows(.fill, .automatic)
                .rowSpacing(10)
                // THE DETAIL AS THE HAND DRAWS IT: gone back, it goes on from
                // there into its card at the speed it had.
                .translationY($down)
                .scaleX($size)
                .scaleY($size)
                // Let go short, it stands again on a spring.
                .motionLaw(.spring(response: .milliseconds(320), damping: 0.88), for: $down)
                .motionLaw(.spring(response: .milliseconds(320), damping: 0.88), for: $size)
            }

            /// The hand on the detail: a short spring a step behind it, still
            /// moving at the hand's speed as the hand lets go.
            private func pulled(_ pan: PanUpdate) throws {
                let following = MotionLaw.spring(response: .milliseconds(80), damping: 1)
                switch pan.phase {
                case .began:
                    break
                case .changed:
                    let pull = max(pan.total.y, 0)
                    try $down.motionChannel?.move(to: pull, following)
                    try $size.motionChannel?.move(to: max(0.5, 1 - pull / 600), following)
                case .ended where pan.total.y > 120 || pan.velocity.y > 800:
                    close()
                default:
                    (down, size) = (0, 1)
                }
            }
        }

        private func openFront() async throws {
            guard opened == nil, let front = front else { return }
            try await change("Opened \(front.name)") { opened = front }
        }

        private func back() async throws {
            guard let card = opened else { return }
            try await change("Back from \(card.name)") { opened = nil }
        }

        private func closeFront() async throws {
            guard opened == nil, let front = front else { return }
            try await change("Closed \(front.name)") { close(front) }
        }

        private func undo() async throws {
            guard let card = closed.last else { return }
            try await change("Brought back \(card.name)") { bringBack(card) }
        }

        private func bringBackSaying(_ card: Card) {
            bringBack(card)
            said = "Brought back \(card.name)"
        }

        /// Makes `update` a change of the board and says how what it started ended.
        private func change(_ words: String, _ update: () -> Void) async throws {
            let change = try board.presentationChange(update)
            said = "\(words) · under way"
            said = switch try await change.settled() {
            case .settled: "\(words) · settled"
            case .interrupted: "\(words) · interrupted"
            case .notPresented: "\(words) · not presented"
            }
        }

        /// The card in front, as the turn stands.
        private var front: Card? {
            cards.isEmpty ? nil : cards[min(max(Int(turn.rounded()), 0), cards.count - 1)]
        }

        /// The card `card` closed: the others close up, the one in front staying in front.
        private func close(_ card: Card) {
            guard cards.count > 1, let leaving = cards.firstIndex(of: card) else { return }
            let shown = min(max(Int(turn.rounded()), 0), cards.count - 1)
            cards.remove(at: leaving)
            closed.append(card)
            turn = Double(min(leaving < shown ? shown - 1 : shown, cards.count - 1))
        }

        /// The card `card` back on the board, where it stood among the cards still on it.
        private func bringBack(_ card: Card) {
            closed.removeAll { $0 == card }
            let order = Self.all.filter { $0 == card || cards.contains($0) }
            cards = order
        }


        /// The card `name` taken to `place`, the others making room.
        private func move(_ name: String, to place: Int) {
            guard let from = cards.firstIndex(where: { $0.name == name }), from != place else { return }
            let card = cards.remove(at: from)
            cards.insert(card, at: place)
        }

        /// A deck: the card in front in the middle, those after it under it to
        /// the right, smaller the farther they go.
        private static func place(_ index: Int, _ turn: Double, _ room: Rect) -> Placement {
            let step = Double(index) - turn
            let width = min(room.width * 0.42, 170)
            let height = min(width * 1.35, room.height)
            let far = min(abs(step), 3)
            return Placement(
                Rect(x: room.width / 2 - width / 2 + step * width * 0.62, y: (room.height - height) / 2,
                     width: width, height: height),
                transform: .scale(1 - far * 0.08),
                opacity: min(max(3.4 - abs(step), 0), 1),
                zIndex: 100 - Int((abs(step) * 10).rounded()))
        }

        /// A grid of three columns, the cards in their order.
        private static func cell(_ index: Int, _ room: Rect) -> Placement {
            let gap = 10.0
            let width = (room.width - gap * 2) / 3
            let height = min(width * 1.2, (room.height - gap) / 2)
            return Placement(Rect(
                x: Double(index % 3) * (width + gap), y: Double(index / 3) * (height + gap),
                width: width, height: height))
        }

        /// One card: its color and name, lifted while the hand holds it, opened by a press.
        struct BoardCard: View {
            let card: Card
            let open: @MainActor @Sendable () throws -> Void

            var body: some View {
                ZStack {
                    Rectangle()
                        .fill(card.color)
                        .cornerRadius(14)
                    Text(card.name)
                        .font(.size(17).weight(.semibold))
                        .textColor(.white)
                        .alignment(horizontal: .center, vertical: .center)
                }
                // ONE TRANSITION ID WITH ITS DETAIL, its name: opened, the detail
                // grows from it; back, the detail shrinks into it as its deck comes.
                .transitionID(card.name)
                .motionLaw(.eased(.milliseconds(600), curve: .sineInOut))
                // LIFTED WHILE THE HAND HOLDS IT: the card's own state.
                .controlState(.dragging) { $0.scale(1.1) }
                // THE HAND TAKES THE CARD ITSELF once a press has stood still on it.
                .interaction(.drag(.all, begins: .longPress))
                .onTapped { try open() }
                .accessibilityIdentifier("board.card.\(card.name)")
            }
        }
        """#,
        "ComplaintsSample": #"""
        // Sources/Samples/Fundamentals/ComplaintsSample.swift
        /// What the library said while the page showed, oldest first.
        @State private var heard: [String] = []

        /// A list of two, for a write past its end.
        @State private var pair = [1, 2]

        /// How many presses landed.
        @State private var presses = 0

        var body: some View {
            VStack {
                Button("Write past the end of a list", action: writePastTheEnd)
                    .alignment(horizontal: .center)

                // The second press supersedes the first, whose write is refused.
                Button("Press twice, quickly", policy: .cancelPrevious, action: pressLate)
                    .alignment(horizontal: .center)

                Text("\(presses) press(es) landed")
                    .alignment(horizontal: .center)

                ForEach(Array(heard.enumerated()), id: \.offset) { item in
                    Text(item.element)
                        .font(.size(12))
                }
            }
            .spacing(10)
            .onCreated {
                // Each complaint comes on the thread that complained, and is posted here: its code, then its words.
                let heard = $heard
                Complaints.route { complaint in heard.post { $0 + ["\(complaint)"] } }
            }
            .onDestroying { Complaints.route(to: nil) }
        }

        private func writePastTheEnd() {
            // A binding to the third element of a list of two: the write is dropped.
            let third = $pair[2]
            third.wrappedValue = 3
        }

        private func pressLate() async throws {
            try? await Task.sleep(for: .seconds(1))
            presses += 1
        }
        """#,
        "ConcurrentAnimationSample": #"""
        // Sources/Samples/Animation/ConcurrentAnimationSample.swift
        @State private var playing = false

        /// One driven state per bar, FOUR of them for the example: an array works
        /// as well - one position of it, `$hops[2]`, drives a bar as a state of its
        /// own does - and four names show four independent movements plainly.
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
                                    .alignment(vertical: .bottom)
                            }
                        }
                        .spacing(10)
                        .alignment(horizontal: .center)
                        .height(92)

                        Text("in concert")
                            .opacity($breath)
                            .font(.size(15))
                            .textColor(Palette.onAccent)
                            .textAlignment(horizontal: .center)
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
                .alignment(horizontal: .center)
            }
            .onDestroying {
                playing = false
            }
            .spacing(12)
        }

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
            Button(caption, policy: .ignoreWhileRunning, action: act)
        }
        """#,
        "ConcurrentStateSample": #"""
        // Sources/Samples/State/ConcurrentStateSample.swift
        /// The shared count every task adds to. `$total` - the binding - is what the
        /// tasks capture: it crosses to the cooperative pool, and is posted to.
        @State private var total = 0

        /// How many landed last run, to say out loud that none were lost.
        @State private var expected = 0

        @State private var running = false

        var body: some View {
            VStack {
                // The 200 posts land here as renders: this closure reads `total`, and
                // the reading says how many it was actually built for.
                DebugInfoLabel()

                Text("\(total)")
                    .font(.size(56).weight(.bold))
                    .textColor(total == 0 ? Palette.subtle : Palette.accent)
                    .textAlignment(horizontal: .center)

                // The proof: after a run, the count equals what was asked for.
                Text(running
                    ? "Counting on 200 tasks at once…"
                    : (expected == 0
                        ? "Press to count 200 × 100 on 200 concurrent tasks"
                        : "\(total) of \(expected) landed - none lost"))
                    .font(.size(13))
                    .textColor(total == expected && expected != 0 ? Palette.accent : Palette.subtle)
                    .textAlignment(horizontal: .center)

                Button(running ? "Counting…" : "Count from 200 tasks at once", policy: .ignoreWhileRunning, action: count)
                    .isEnabled(!running)
                    .alignment(horizontal: .center)
            }
            .spacing(16)
        }

        private func count() async throws {
            running = true
            total = 0
            expected = 200 * 100

            // The BINDING: a task cannot write the state, which is the
            // UI thread's, so it posts to it. Each task counts on its
            // own and posts once; `post { $0 + counted }` runs every
            // change over the one before, so all 200 land. Their jobs
            // are queued before the group ends, so the line after it
            // finds the total whole.
            let counter = $total

            await withTaskGroup(of: Void.self) { group in
                for _ in 0 ..< 200 {
                    group.addTask {
                        var counted = 0
                        for _ in 0 ..< 100 { counted += 1 }
                        counter.post { [counted] in $0 + counted }
                    }
                }
            }

            running = false
        }

        // In a handler, just write it: it runs on MainActor, the UI thread.
        // From a task, post it - on every host, the Web included:
        //
        //     total = value
        //     $total.post(value)
        """#,
        "ConnectivitySample": #"""
        // Sources/Samples/Environment/ConnectivitySample.swift
        /// The network, as the host last reported it.
        @Environment(\.device) var device

        var body: some View {
            // The list is the host's answer as given, and a host may report one
            // entry per adapter, so repeats are collapsed for display and the
            // value stays untouched. Sorted, because a Set's own order changes
            // run to run.
            let transports = Set(device.connectivity.transports.map { "\($0)" })
                .sorted()
                .joined(separator: ", ")

            return VStack {
                // The connection is read here, so a change to it builds this
                // closure.
                DebugInfoLabel()

                Text(device.connectivity.networkAccess == .internet ? "online" : "offline")
                    .font(.size(34).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text("access · \(device.connectivity.networkAccess)")
                    .font(.size(15))
                Text("via · \(transports.isEmpty ? "nothing reported" : transports)")
                    .font(.size(15))

                Button("Save to the cloud") {}
                    .isEnabled(device.connectivity.networkAccess == .internet)
                    .alignment(horizontal: .center)
            }
            .spacing(10)
        }
        """#,
        "ContentBarSearch": #"""
        // Sources/Samples/Navigation/BarSearchSample.swift
        @Environment(\.device) private var device
        @State private var query = ""
        @State private var look = BarItemLook.automatic
        @State private var collapses = false

        /// The looks this platform gives a toolbar's items, its own first.
        private var looks: [BarItemLook] {
            [.automatic, .plain, .glass, .rounded].filter {
                $0 == .automatic || device.honors(BarElementContract.barItemLook, on: ToolbarContract.self, value: $0)
            }
        }

        var body: some View {
            VStack {
                Text("Search from this toolbar; Clear takes the words away.")
                    .font(.size(14))

                Toolbar {
                    Button("Clear") { query = "" }
                        .isEnabled(!query.isEmpty)
                    SearchField($query)
                        .placeholder("Search here")
                        .collapses(collapses ? .always : .automatic)
                        .accessibilityIdentifier("bar-search.inline")
                }
                .barItemLook(look)

                Picker(looks, selection: $look) { ".\($0)" }
                    .accessibilityLabel("Look")
                    .kind(.segmented)
                SwitchRow("Always a magnifier", $collapses)

                SearchedRows(query: query)
            }
            .spacing(12)
        }

        /// The rows whose names begin with what is searched for - every row while nothing is.
        private struct SearchedRows: View {
            let query: String

            private let items = ["Alpha", "Beta", "Gamma", "Delta"]

            private var matches: [String] {
                query.isEmpty ? items : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
            }

            var body: some View {
                VStack {
                    ForEach(matches) { Text($0).font(.size(15)) }

                    Text(matches.isEmpty ? "Nothing matches \"\(query)\"" : "\(matches.count) of \(items.count) shown")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(6)
            }
        }
        """#,
        "ContextMenuSample": #"""
        // Sources/Samples/Navigation/ContextMenuSample.swift
        @State private var items = ["Alpha", "Beta", "Gamma"]
        @State private var chosen = "nothing yet"
        @State private var large = false
        @State private var removable = true
        @State private var offersRemove = true

        var body: some View {
            VStack {
                // What was chosen is read here, so every menu item that acts
                // builds this closure.
                DebugInfoLabel()

                VStack {
                    ForEach(Array(items.enumerated()), id: \.offset) { pair in
                        let (index, item) = pair
                        return Text(item)
                            .font(.size(large ? 20 : 16))
                            .padding(horizontal: 14, vertical: 10)
                            .background(Palette.raised)
                            .contextMenu {
                                Button {
                                    duplicate(at: index)
                                } label: {
                                    Label("Duplicate", icon: "menu_duplicate.png")
                                }

                                Menu {
                                    Button("To the top") { moveToTop(at: index) }
                                        .isEnabled(index > 0)
                                } label: {
                                    Label("Move", icon: .up)
                                }

                                // Words heading the section they start, and a
                                // setting under them: its check follows the
                                // state, and choosing it turns the state over.
                                Text("View")
                                Toggle("Large text", isOn: $large)

                                // Shown, with its line, as the second switch says.
                                Separator()
                                    .isVisible($offersRemove)

                                // Enabled as the first switch below says.
                                Button {
                                    remove(at: index)
                                } label: {
                                    Label("Remove", icon: "menu_remove.png")
                                }
                                .role(.destructive)
                                .isEnabled($removable)
                                .isVisible($offersRemove)
                            }
                    }
                }
                .spacing(2)

                Toggle("Rows can be removed", isOn: $removable).kind(.switch)
                    .accessibilityIdentifier("switch.rows.can.be.removed")

                Toggle("Remove in the menu", isOn: $offersRemove).kind(.switch)
                    .accessibilityIdentifier("switch.remove.in.the.menu")

                Text("Last: \(chosen)")
                    .font(.size(13))
                    .textColor(Palette.accent)

                Button("Start again", action: startAgain)
                    .alignment(horizontal: .start)
            }
            .spacing(12)
        }

        private func duplicate(at index: Int) {
            items.insert(items[index] + " copy", at: index + 1)
            chosen = "duplicated \(items[index])"
        }

        private func moveToTop(at index: Int) {
            let item = items.remove(at: index)
            items.insert(item, at: 0)
            chosen = "moved \(item) to the top"
        }

        private func remove(at index: Int) {
            chosen = "removed \(items.remove(at: index))"
        }

        private func startAgain() {
            items = ["Alpha", "Beta", "Gamma"]
            chosen = "nothing yet"
            large = false
            removable = true
            offersRemove = true
        }
        """#,
        "ControlContentSample": #"""
        // Sources/Samples/BasicInput/ControlContentSample.swift
        @State private var opened = 0
        @State private var sorting = "Sorted by name"
        @State private var notifications = true

        var body: some View {
            VStack {
                Text("Press the row and hold: its arrow dims while the press stands.")
                    .font(.size(14))

                // One control: its label names it to a screen reader and is what a menu or a bar would show of it, and a
                // press on its content is its own.
                Button(action: open) {
                    Label("My account", icon: .person)
                } content: {
                    HStack {
                        VStack {
                            // The views are the application's own, and so are their colors on the button's.
                            Text("My account")
                                .textColor(Palette.onAccent)
                            Text("Manage your profile")
                                .font(.size(12))
                                .textColor(Palette.onAccent)
                                .opacity(0.75)
                        }
                        .spacing(2)

                        Spacer()

                        // A part's look while the button holding it is pressed: no content is made again.
                        Image(.forward)
                            .tint(Palette.onAccent)
                            .controlState(.pressed, of: Button.self) { $0.opacity(0.3) }
                    }
                    .spacing(12)
                }
                .accessibilityIdentifier("content.row")

                Text("Opened \(opened) times")
                    .font(.size(13))
                    .textColor(Palette.accent)

                Text("Choose a sorting: the row says it. Its click takes the next one, its arrow opens them all.")
                    .font(.size(14))

                // Words carried from a state: the button and the text in its content take the same state, so the text
                // follows it as the button's name does, with no content made again. A button with a menu beside it
                // shows content the same way: its click is its own, its arrow opens the menu.
                Button($sorting, action: sortNext) {
                    HStack {
                        Image(.menu)
                            .tint(Palette.onAccent)
                        Text($sorting)
                            .textColor(Palette.onAccent)
                            .alignment(vertical: .center)
                        Spacer()
                    }
                    .spacing(12)
                }
                .menu {
                    Button("Name") { sorting = "Sorted by name" }
                    Button("Date") { sorting = "Sorted by date" }
                }
                .accessibilityIdentifier("content.sort")

                Text("Turn the setting: its detail dims while it is off.")
                    .font(.size(14))

                // A toggle shows content where its words stand, its switch or its box beside it.
                Toggle("Notifications", isOn: $notifications) {
                    VStack {
                        Text("Notifications")
                        Text("Sound and badge")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .controlState(.off, of: Toggle.self) { $0.opacity(0.4) }
                    }
                    .spacing(2)
                }
                .accessibilityIdentifier("content.setting")

                // A link shows content too: its address and its one opening stay its own, its words name it.
                Link("StateUI's documentation", address: "https://stateui.dev/docs") {
                    HStack {
                        Image(.link)
                        VStack {
                            Text("Documentation")
                                .textColor(Palette.accent)
                            Text("stateui.dev")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)
                    }
                    .spacing(8)
                }
                .accessibilityIdentifier("content.link")
            }
            .spacing(16)
        }

        private func open() {
            opened += 1
        }

        private func sortNext() {
            sorting = sorting == "Sorted by name" ? "Sorted by date" : "Sorted by name"
        }
        """#,
        "ControlLabelSample": #"""
        // Sources/Samples/BasicInput/ControlLabelSample.swift
        @State private var title = "Save"
        @State private var picture = Picture.star
        @State private var side = IconSide.automatic
        @State private var enabled = true
        @State private var locked = false
        @State private var lockWaits = false
        @State private var saves = 0

        /// The pictures the button's label may take, one of them none.
        enum Picture: CaseIterable {
            case star, save, none

            var icon: ImageSource? {
                switch self {
                case .star: .star
                case .save: .save
                case .none: nil
                }
            }
        }

        /// The button as every place takes it: the page stands its picture
        /// where the label says, a bar and a menu where they do.
        private var save: Button {
            Button {
                saves += 1
            } label: {
                Label($title, icon: picture.icon).iconSide($side)
            }
            .isEnabled(enabled)
        }

        /// One picture while on, another while off.
        private var lock: Toggle {
            Toggle(isOn: $locked) { Label("Lock", icon: locked ? .lock : .unlock) }
        }

        private var docs: Link {
            Link(address: "https://github.com/swiftlang/swift") {
                Label("Swift on GitHub", icon: .link)
            }
        }

        var body: some View {
            VStack {
                HStack {
                    save.accessibilityIdentifier("control-label.save")
                    lock.kind(.button).accessibilityIdentifier("control-label.lock")
                }
                .spacing(12)

                docs

                Text("Saved \(saves) times, \(locked ? "locked" : "unlocked")")
                    .font(.size(14))
                    .accessibilityIdentifier("control-label.said")

                Text("Open this line's menu")
                    .padding(horizontal: 14, vertical: 10)
                    .background(Palette.raised)
                    .contextMenu {
                        save
                        lock
                        docs
                    }

                TextField($title)
                    .placeholder("Words")
                    .accessibilityIdentifier("control-label.words")

                Picker(Picture.allCases, selection: $picture) { Label("\($0)".titled, icon: $0.icon) }
                    .accessibilityLabel("Picture")
                    .accessibilityIdentifier("control-label.picture")

                Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                    .accessibilityLabel("Picture's side")

                SwitchRow("Enabled", $enabled)
                SwitchRow("Lock behind More", $lockWaits)
            }
            .spacing(16)
            .toolbar {
                save
                lock.placement(at: lockWaits ? .overflow : nil)
                docs.placement(at: .overflow)
            }
        }
        """#,
        "ControlStateSample": #"""
        // Sources/Samples/Styles/ControlStateSample.swift
        @State private var enabled = true
        @State private var presses = 0
        @State private var entered = "Normal"

        /// How big the hint beside the buttons is drawn: a press sends it up and
        /// back through its channel, and the hint shows each frame of it.
        @State private var hintScale = 1.0

        var body: some View {
            VStack {
                // A state describes the button alone. This closure reads `entered`,
                // which the handler writes, `presses` and `enabled` - so the count
                // follows what was heard and pressed, not the look.
                DebugInfoLabel()

                SectionTitle("On the control, not in a style")

                // TWO OF THEM, SIDE BY SIDE, because the difference is the point:
                // hold each one down and the left crosses to its pressed color
                // while the right arrives at it.
                HStack {
                    // Written on the CONTROL rather than in a style. The states after
                    // the dot are the ones a Button actually enters: .pressed is there,
                    // and .on - which is a Toggle's - does not compile.
                    Button(enabled ? "Hold me" : "Disabled") { presses += 1 }
                        // THE SCALE IS A RULE OF EACH STATE: smaller while held,
                        // its own size again let go - and disabled under a press,
                        // its own size too, as .disabled comes first.
                        .scale(1)
                        .controlState(.hovered)
                        .controlState(.pressed) { $0.background(Palette.brand).scale(0.94) }
                        .controlState(.disabled) { $0
                            .background(Palette.outline)
                            .textColor(Palette.disabled)
                            .scale(1)
                        }
                        .motionLaw(.eased(.milliseconds(90)), .transform)
                        .onControlStateChanged { entered = $0.name }
                        // ENTERING PRESSED STARTS SOMETHING ELSE: the hint grows
                        // once and comes back, though the button is let go first.
                        .onControlStateChanged([.pressed], policy: .cancelPrevious) { _ in
                            guard let channel = $hintScale.motionChannel else { return }
                            let up = try channel.move(to: 1.08, .eased(.milliseconds(90)))
                            guard case .reached = try await up.result() else { return }
                            try channel.move(to: 1, .eased(.milliseconds(140)))
                        }

                    // THE SAME STATES, ARRIVING, so the two can be held down side by
                    // side: a control state travels under the control's own motion, and
                    // `.motionLaw(.none)` is what none of it looks like.
                    Button(enabled ? "Hold me too" : "Disabled") { presses += 1 }
                        .motionLaw(.none)
                        .controlState(.pressed) { $0.background(Palette.brand) }
                        .controlState(.disabled) { $0
                            .background(Palette.outline)
                            .textColor(Palette.disabled)
                        }
                }
                // The switch below enables the pair as one branch, through its
                // state: each button takes its disabled look from the branch.
                .isEnabled($enabled)
                .spacing(12)
                .alignment(horizontal: .center)

                Text("Hint")
                    .scale($hintScale)
                    .alignment(horizontal: .center)

                Toggle("Enabled", isOn: $enabled).kind(.switch)
                    .accessibilityIdentifier("control-states.enabled")
                    .alignment(horizontal: .center)

                Text("entered \(entered) · pressed \(presses) times")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ConverterSample": #"""
        // Sources/Samples/Fundamentals/ConverterSample.swift
        /// The one value the first three rows are about, in 0 to 1.
        @State private var volume = 0.2

        /// A temperature, kept in Celsius and shown in both scales.
        @State private var celsius = 20.0

        /// Two sides of a rectangle, worked into its area.
        @State private var width = 120.0

        @State private var height = 80.0

        /// What the seventh row calls the rectangle - a third source, and a text
        /// among the numbers.
        @State private var named = "panel"

        /// How many cells, and how wide each: the last row's bar is as wide as
        /// both together.
        @State private var columns = 2.0

        @State private var cell = 80.0

        var body: some View {
            // Every row is a closure of its own, and every one of them takes
            // its own reading - which is how you see that NONE of them is ever
            // built again: nothing here reads a value, it is all bindings.
            VStack {
                row("1 · the source, 0 to 1") {
                    // The source, as it is.
                    Slider($volume)
                        .accessibilityIdentifier("converters.volume")
                        .accessibilityLabel("Volume, 0 to 1")
                        .minimum(0)
                        .maximum(1)
                        .tint(Palette.accent)
                    DebugInfoLabel()
                }

                row("2 · the same state in percent") {
                    // THE SAME STATE IN PERCENT: a second state the host carries,
                    // worked out from `volume` whenever it is written - and a drag
                    // comes back through `back`, in the source's own terms and type.
                    Slider($volume.convert { $0 * 100 } back: { $0 / 100 })
                        .accessibilityIdentifier("converters.volume.percent")
                        .accessibilityLabel("Volume, in percent")
                        .minimum(0)
                        .maximum(100)
                        .tint(Palette.subtle)
                    DebugInfoLabel()
                }

                row("3 · a caption from the conversion") {
                    // A caption from the conversion: words the host writes.
                    Text($volume.convert { "\(Int(($0 * 100).rounded()))%" })
                        .font(.size(17))
                    DebugInfoLabel()
                }

                row("4 · one temperature, two scales") {
                    // TWO STEPPERS ON ONE STATE, IN TWO SCALES - and the steps are
                    // what keep the two captions honest: 5 °C IS 9 °F, exactly, and
                    // the ends line up too (-20 °C = -4 °F, 60 °C = 140 °F), so
                    // every value either stepper can reach is a whole number in
                    // both. A step of one on each would leave the state on 20.56
                    // and the two captions would round it their own way.
                    HStack {
                        Stepper($celsius)
                            .accessibilityIdentifier("converters.celsius")
                            .accessibilityLabel("Celsius")
                            .step(5)
                            .minimum(-20)
                            .maximum(60)
                        Text($celsius.convert { "\(Int($0)) °C" })
                            .font(.size(15))
                    }
                    .spacing(10)
                    HStack {
                        Stepper($celsius.convert { $0 * 9 / 5 + 32 } back: { ($0 - 32) * 5 / 9 })
                            .accessibilityIdentifier("converters.fahrenheit")
                            .accessibilityLabel("Fahrenheit")
                            .step(9)
                            .minimum(-4)
                            .maximum(140)
                        Text($celsius.convert { "\(Int($0 * 9 / 5 + 32)) °F" })
                            .font(.size(15))
                    }
                    .spacing(10)
                    DebugInfoLabel()
                }

                row("5 · two states into one") {
                    // TWO STATES INTO ONE: an engine following both.
                    Slider($width)
                        .accessibilityIdentifier("converters.width")
                        .accessibilityLabel("Width")
                        .minimum(20)
                        .maximum(200)
                    Slider($height)
                        .accessibilityIdentifier("converters.height")
                        .accessibilityLabel("Height")
                        .minimum(20)
                        .maximum(200)
                    // The sides as they are shown, whole, and their product - not the product of what
                    // the sliders hold, which would disagree with the sides it names.
                    Text(.multi($width, $height).convert { w, h in
                        let (across, down) = (Int(w.rounded()), Int(h.rounded()))
                        return "\(across) × \(down) = \(across * down)"
                    })
                        .font(.size(17))
                    DebugInfoLabel()
                }

                row("6 · a field is handed the state") {
                    // A FIELD IS HANDED THE STATE TOO: `TextField($named)` reads nothing
                    // at build, and what is typed lands on `named` as the host's
                    // own write - so this row stays at one as well.
                    TextField($named)
                        .accessibilityIdentifier("converters.named")
                        .accessibilityLabel("A name for it")
                        .placeholder("Call it something")
                    DebugInfoLabel()
                }

                row("7 · as many as you like") {
                    // AS MANY AS YOU LIKE: `.multi` names the states and `convert`
                    // is the arithmetic over them, in the order they were named -
                    // two or more, of any types the host carries. Nothing
                    // is read here, so typing above rewrites this caption without
                    // building it.
                    Text(.multi($named, $width, $height)
                            .convert { "\($0): \(Int($1.rounded())) × \(Int($2.rounded()))" })
                        .font(.size(17))
                    DebugInfoLabel()
                }

                row("8 · a result with a motion of its own") {
                    // TWO SOURCES, ONE RESULT, ITS OWN LAW: the bar's width is
                    // where both are GOING, multiplied - worked out once a write -
                    // and it travels there on a spring declared for the result
                    // alone. The sources are plain numbers: nothing animates them.
                    let area = Binding<Double>.multi($columns, $cell).convert { $0 * $1 }
                    Rectangle()
                        .fill(Palette.accent)
                        .height(12)
                        .cornerRadius(6)
                        .width(area)
                        .motionLaw(.spring(), for: area)
                        .alignment(horizontal: .start)
                        .accessibilityIdentifier("converters.bar")
                    // The same result with no motion: the destination, at once.
                    Text(.multi($columns, $cell).convert { "going to \(Int($0 * $1))" })
                        .accessibilityIdentifier("converters.going")
                        .font(.size(15))
                    // One handler, two writes: the result is worked out once, from both.
                    Button("Change both") { (columns, cell) = columns == 2 ? (3, 100) : (2, 80) }
                        .accessibilityIdentifier("converters.both")
                    DebugInfoLabel()
                }
            }
            .spacing(10)
        }

        /// One row: a caption, then the content in a stack of its own, so the
        /// reading taken inside the content is that stack's alone.
        private func row<Content: Views>(_ caption: String, @ViewBuilder _ content: @escaping () -> Content) -> some View {
            ZStack {
                VStack {
                    Text(caption)
                        .font(.size(11))
                        .textColor(Palette.subtle)

                    VStack(content: content)
                        .spacing(4)
                }
                .spacing(6)
            }
            .style(.card)
            .padding(10)
            .shape(.roundedRectangle(8))
            .stroke(Palette.outline)
        }
        """#,
        "Cube3D": #"""
        // Sources/Samples/Interop/Cube3D.swift
        /// What color the cube is painted.
        ///
        /// A closed vocabulary, so it crosses as its member's number, and the host's
        /// registration is handed it back as a `CubeColor` rather than as that number.
        public enum CubeColor: Int32, CaseIterable, HostRepresentable {
            /// Teal.
            case teal = 0

            /// Amber.
            case amber = 1

            /// Violet.
            case violet = 2
        }

        /// The gallery's own cube, declared: its node type, the tier it wears,
        /// and its members, each with its value's type.
        public enum Cube3DContract: ElementContract {
            public static let nodeType: NodeType = "Gallery.Cube3D"
            public static let tiers: [any Tier.Type] = [ViewContract.self]

            /// How long the cube's edge is, as a share of the room the view is given,
            /// 0 through 1. A size HAS a half way, so a change travels and an animation of
            /// it is a cube that grows.
            public static let size = ElementProperty<Self, Double>("size")

            /// Which color the cube is painted. A vocabulary has no half way, so a
            /// change does not travel.
            public static let color = ElementProperty<Self, CubeColor>("color", travels: false)

            /// Whether the cube turns. Stopped, it holds the angle it had.
            public static let isSpinning = ElementProperty<Self, Bool>("isSpinning", travels: false)

            public static let members: [any ContractMember] = [size, color, isSpinning]
        }

        /// A cube drawn on the GPU by a control the application registered with its
        /// host, described here like a built-in one.
        ///
        /// Nothing about the drawing is described here and nothing about the
        /// description is drawn here: this side owns what the cube should be, and the
        /// host owns the frames that make it so.
        public struct Cube3D: ElementView {
            public var node = Node(contract: Cube3DContract.self)

            /// A cube at whatever size, color and motion its modifiers say.
            public init() {}

            /// How long the cube's edge is, as a share of the room the view is given,
            /// 0 through 1.
            public func size(_ value: Double) -> Self {
                setValue(Cube3DContract.size, value)
            }

            /// The same edge, animated by the host from a state.
            ///
            ///     @State private var size = 0.6
            ///
            ///     Cube3D().size($size)
            ///
            ///     Slider($size).minimum(0.2).maximum(1)
            ///
            /// The state is handed to the host, which carries the property from it, so
            /// the view writing this line is not a reader of it: a slider bound to the
            /// same state grows the cube on the host's own frames, and nothing here is
            /// built again for it.
            ///
            /// `.animated`: the host animates it on the state's channel - so
            /// `$size.motionChannel?.move(to: 1)` grows the cube the way it moves any
            /// other animated value.
            public func size(_ state: Binding<Double>) -> Modified {
                setValue(Cube3DContract.size, on: state, as: .animated)
            }

            /// Which color the cube is painted.
            public func color(_ value: CubeColor) -> Self {
                setValue(Cube3DContract.color, value)
            }

            /// Whether the cube turns.
            public func isSpinning(_ value: Bool) -> Self {
                setValue(Cube3DContract.isSpinning, value)
            }

            /// The same, set by the host from a state as it stands: a switch bound to
            /// the state stops and starts the cube, and nothing here is built again.
            public func isSpinning(_ state: Binding<Bool>) -> Modified {
                setValue(Cube3DContract.isSpinning, on: state, as: .oneWay)
            }
        }
        """#,
        "Cube3DSample": #"""
        // Sources/Samples/Animation/Cube3DSample.swift
        @State private var size = 0.6
        @State private var color = CubeColor.teal
        @State private var spinning = true

        var body: some View {
            VStack {
                DebugInfoLabel()

                Cube3D()
                    .size($size)
                    .color(color)
                    .isSpinning($spinning)
                    .accessibilityIdentifier("cube3D.cube")
                    .accessibilityLabel("Cube")
                    .alignment(horizontal: .center)

                Text($size.convert { "Edge: \(Int($0 * 100))% of the view" })
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Slider($size)
                    .accessibilityIdentifier("cube3D.size")
                    .accessibilityLabel("Edge")
                    .minimum(0.2)
                    .maximum(1)
                    .tint(Palette.accent)

                Picker(CubeColor.allCases, selection: $color) { "\($0)".titled }
                    .accessibilityIdentifier("cube3D.color")
                    .accessibilityLabel("Color")
                    .placeholder("Color")

                Toggle("Spin", isOn: $spinning).kind(.switch)
                    .accessibilityIdentifier("cube3D.spin")
                    .tint(Palette.accent)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "CurvedChart": #"""
        // Sources/Samples/Shapes/CanvasAnimationSample.swift
        @State private var rising = true

        var body: some View {
            VStack {
                DebugInfoLabel()

                Canvas {
                    let left = Point(x: 6, y: rising ? 88 : 18)
                    let right = Point(x: 238, y: rising ? 18 : 88)
                    let curve = PathGeometry(from: left) { path in
                        path.cubic(to: right, control1: Point(x: 122, y: left.y), control2: Point(x: 122, y: right.y))
                    }

                    // Fill a closed copy so the stroke follows only the top edge.
                    Draw.fillColor(Palette.accent.opacity(0.18))
                    Draw.fillPath(filledArea(under: curve))
                    Draw.strokeColor(Palette.accent)
                    Draw.lineWidth(4)
                    Draw.strokePath(curve)
                    Draw.fillColor(Palette.accent)
                    for point in [left, right] {
                        Draw.fillEllipse(x: point.x - 5, y: point.y - 5, width: 10, height: 10)
                    }
                }
                .width(244)
                .height(112)
                .alignment(horizontal: .center)
                .motionLaw(.eased(.milliseconds(560), curve: .sineInOut))

                Button("Reverse slope") { rising.toggle() }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func filledArea(under curve: PathGeometry) -> PathGeometry {
            var area = curve
            area.line(to: Point(x: 238, y: 108))
            area.line(to: Point(x: 6, y: 108))
            area.close()
            return area
        }
        """#,
        "DatePickerSample": #"""
        // Sources/Samples/DateTime/DatePickerSample.swift
        @State private var due = LocalDate(year: 2026, month: 8, day: 2)
        @State private var chosen = ""
        @State private var picks = 0

        var body: some View {
            VStack {
                // `due` is printed below, so picking a day builds this closure; the
                // picker itself is handed the state.
                DebugInfoLabel()

                DatePicker($due)
                    .accessibilityIdentifier("datePicker.due")
                    .accessibilityLabel("Due date")
                    .minimum(LocalDate(year: 2020, month: 1, day: 1))
                    .maximum(LocalDate(year: 2030, month: 12, day: 31))
                    .format(.long)
                    .onDateChanged { date in
                        chosen = date.text
                        picks += 1
                    }

                Text("Due \(due.text)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Text(picks == 0
                    ? "onDateChanged has not fired"
                    : "onDateChanged: \(chosen), \(picks) so far")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                // A day written from the TREE is not a pick: the field moves and
                // the count stays where it is.
                Button("Push it to New Year") { due = LocalDate(year: 2027, month: 1, day: 1) }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "DeviceDisplaySample": #"""
        // Sources/Samples/Environment/DeviceDisplaySample.swift
        /// The main display, as the host measures it.
        @Environment(\.device) var device

        var body: some View {
            VStack {
                // The display is read here, so each change the host reports
                // builds this closure.
                DebugInfoLabel()

                Text("\(Int(device.display.width ?? 0)) × \(Int(device.display.height ?? 0)) px")
                    .font(.size(28).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text(device.display.density.map { density in
                    "\(Int((device.display.width ?? 0) / density)) × "
                        + "\(Int((device.display.height ?? 0) / density)) pt at \(density)x"
                } ?? "density not said")
                    .font(.size(15))

                Text("orientation · \(device.display.orientation)")
                    .font(.size(15))
                Text("rotation · \(device.display.rotation)")
                    .font(.size(15))
                Text(device.display.refreshRate.map { "refresh · \(Int($0)) Hz" } ?? "refresh · not said")
                    .font(.size(15))
            }
            .spacing(10)
        }
        """#,
        "DeviceInfoSample": #"""
        // Sources/Samples/Environment/DeviceInfoSample.swift
        /// The machine's facts - the formFactor among them, which this gallery
        /// itself builds by.
        @Environment(\.device) var device

        /// The app's facts, from its own manifest.
        @Environment(\.application) var app

        var body: some View {
            VStack {
                // These facts stand still, so this closure stands at one build.
                DebugInfoLabel()

                Text("\(app.info.name) \(app.info.version) (\(app.info.build))")
                    .font(.size(22).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text(app.info.packageName)
                    .font(.size(15))

                Text("device · \(device.info.manufacturer) \(device.info.model)")
                    .font(.size(15))
                Text("system · \(device.info.platform) \(device.info.platformVersion)")
                    .font(.size(15))
                Text("formFactor · \(device.info.formFactor)")
                    .font(.size(15))
                Text("virtual · \(device.info.isVirtual.map { $0 ? "yes" : "no" } ?? "not said")")
                    .font(.size(15))
                Text("name · \(device.info.name.isEmpty ? "not said" : device.info.name)")
                    .font(.size(15))
            }
            .spacing(10)
        }
        """#,
        "DialogsSample": #"""
        // Sources/Samples/Navigation/DialogsSample.swift
        @Environment(\.window) private var window
        @State private var answer = "nothing asked yet"
        @State private var name = "Draft 1"

        /// The draft's mark: one character - a family joined into one picture is one.
        @State private var mark = "👨\u{200D}👩\u{200D}👧"

        /// What the draft can be done with.
        enum Share: CaseIterable {
            case mail, message, delete

            /// What each says on its button.
            var title: String {
                switch self {
                case .mail: "Mail"
                case .message: "Message"
                case .delete: "Delete"
                }
            }
        }

        var body: some View {
            VStack {
                // The answer is read here, so every dialog that closes builds
                // this closure.
                DebugInfoLabel()

                // One button, nothing to answer: its action resumes when it is
                // dismissed, so the next line runs with the alert already gone.
                Button("Tell me something", policy: .ignoreWhileRunning) {
                    try await window.alert(
                        "Saved", message: "The draft is safe")
                    answer = "the alert was dismissed"
                }

                // Ask, await, branch - in one place, which is what an act is for.
                // The cancel says the system's own word.
                Button("Ask me a question", policy: .ignoreWhileRunning) {
                    let ok = try await window.confirm(
                        "Delete draft?", message: "This cannot be undone", accept: "Delete")
                    answer = ok ? "Delete pressed" : "cancelled"
                }

                // The answer is the action chosen, as a value - nil for the
                // cancel, or a sheet tapped away where the platform allows that.
                Button("Offer me choices", policy: .ignoreWhileRunning) {
                    let choice = try await window.chooseAction(
                        "Share via", among: Share.allCases, caption: \.title, destructive: .delete)
                    answer = choice.map { "\($0.title) chosen" } ?? "nothing chosen"
                }

                // nil is CANCELLED; an accepted prompt with nothing typed comes
                // back as "" - an empty answer, which is still an answer.
                Button("Ask me to type", policy: .ignoreWhileRunning) {
                    let typed = try await window.prompt(
                        "Rename", message: "A new name for the draft",
                        placeholder: "Name", initialValue: name, maximumLength: 40)
                    if let typed { name = typed }
                    answer = typed.map { "renamed to '\($0)'" } ?? "cancelled"
                }

                // One character at most, as the user sees one: a letter with its
                // accent laid over it, a family of three joined - a second is cut
                // as it is typed, and a cancel keeps the mark.
                Button("Ask for one character", policy: .ignoreWhileRunning) {
                    let typed = try await window.prompt(
                        "Mark", message: "One character for the draft",
                        placeholder: "Mark", initialValue: mark, maximumLength: 1)
                    if let typed { mark = typed }
                    answer = typed.map { "marked '\($0)'" } ?? "cancelled"
                }

                Text(answer)
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Text("the draft is called '\(name)', marked '\(mark)'")
                    .font(.size(14))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "DragAndDropSample": #"""
        // Sources/Samples/Gestures/DragAndDropSample.swift
        @State private var items = ["Alpha", "Beta", "Gamma"]
        @State private var basket: [String] = []
        @State private var over = false
        @State private var draggable = true
        @State private var finished = "nothing dragged yet"

        /// Whether a drag held over the basket swaps it for a new one, and which
        /// basket stands now.
        @State private var swaps = false
        @State private var basketNumber = 1

        var body: some View {
            VStack {
                // The basket, its light and what the last drag did are read here,
                // so a drop builds this closure.
                DebugInfoLabel()

                Toggle("Allow dragging", isOn: $draggable).kind(.switch)

                HStack {
                    ForEach(items) { item in
                        ZStack {
                            Text(item)
                                .font(.size(14))
                                .padding(horizontal: 12, vertical: 8)
                        }
                        .style(.card)
                        .stroke(Palette.outline)
                        .lineWidth(1)
                        .shape(.roundedRectangle(8))
                        // What travels is decided before the drag starts: a
                        // native drag session needs its payload at once.
                        .dragText(item)
                        .isDraggable($draggable)
                        .onDragStarting { finished = "Dragging \(item)" }
                        // The view that was DRAGGED hears when its own drag ends,
                        // wherever it ended.
                        .onDragEnded { finished = "\(item): drop finished" }
                        .id(item)
                    }
                }
                .spacing(8)

                Text(finished)
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                SectionTitle("Drop here")

                ZStack {
                    VStack {
                        Text("Basket \(basketNumber)")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)

                        Text(over
                            ? "let go to drop it"
                            : (basket.isEmpty ? "nothing yet" : "\(basket.count) dropped"))
                            .font(.size(15))
                            .textAlignment(horizontal: .center)

                        ForEach(Array(basket.enumerated()), id: \.offset) { pair in
                            Text(pair.element)
                                .font(.size(13))
                                .textColor(Palette.subtle)
                                .textAlignment(horizontal: .center)
                        }
                    }
                    .spacing(4)
                    .padding(24)
                }
                .style(.card)
                // Lit while something is over it and dark again once it leaves,
                // which is what the two events are for.
                .stroke(over ? Palette.accent : Palette.outline)
                .lineWidth(over ? 2 : 1)
                .shape(.roundedRectangle(10))
                .background(over ? Palette.selected : .transparent)
                .onDragEntered { over = true }
                .onDragExited { over = false }
                // A drop is not a leave, so the light comes down here too. Words
                // longer than 1 KB are left out.
                .onDropped { text in
                    basket.append(text.utf8.count <= 1024 ? text : "left out: longer than 1 KB")
                    over = false
                }
                // A new basket in the old one's place: the drag goes on over it.
                .id(basketNumber)

                Toggle("Swap the basket while a drag is over it", isOn: $swaps).kind(.switch)
                    .accessibilityIdentifier("drag.swaps")

                Button("Empty it") { basket = [] }
                    .alignment(horizontal: .center)
                    .isEnabled(!basket.isEmpty)
            }
            .spacing(12)
            // A second over the basket swaps it; a drag leaving sooner cancels it.
            .onChanged(over, policy: .cancelPrevious) {
                guard over, swaps else { return }
                try await Task.sleep(for: .seconds(1))
                basketNumber += 1
                over = false
            }
        }
        """#,
        "DrawnAwaySample": #"""
        // Sources/Samples/Gestures/DrawnAwaySample.swift
        @State private var turned = 0
        @State private var moved = 0
        @State private var grown = 0

        var body: some View {
            VStack {
                // The counts are read here, so every tap builds this closure.
                DebugInfoLabel()

                // Turned: its corners stand outside the frame it was laid out in, and a tap on a corner is its own.
                card("Tap the turned card")
                    .rotation(20)
                    .onTapped { turned += 1 }
                    .accessibilityIdentifier("drawnAway.turned")

                // Moved 50 points to the right: a tap where it stands counts, one where its frame lies does not.
                card("Tap the moved card")
                    .translationX(50)
                    .onTapped { moved += 1 }
                    .accessibilityIdentifier("drawnAway.moved")

                // Grown by half: a tap on the grown edge counts.
                card("Tap the grown card")
                    .scale(1.5)
                    .onTapped { grown += 1 }
                    .accessibilityIdentifier("drawnAway.grown")

                Text("Turned \(turned), moved \(moved), grown \(grown)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)
                    .accessibilityIdentifier("drawnAway.counts")
            }
            .spacing(36)
        }

        private func card(_ words: String) -> some View {
            ZStack {
                Text(words)
                    .font(.size(15))
                    .padding(horizontal: 12, vertical: 20)
                    .textAlignment(horizontal: .center)
            }
            .width(180)
            .style(.card)
            // Lit while pressed, so a tap shows where it landed.
            .controlState(.pressed) { $0.background(Palette.selected) }
            .stroke(Palette.outline)
            .lineWidth(1)
            .shape(.roundedRectangle(10))
        }
        """#,
        "DrivenReadingSample": #"""
        // Sources/Samples/Driven/DrivenReadingSample.swift
        /// The bar's width, driven - so neither reading costs a render.
        @State private var width = 60.0

        /// What the engine sampling the bar's width writes: the caption's
        /// words, and how far apart the two readings are. The host shows both;
        /// no body reads them.
        @State private var readings = "going to 60 — showing 60"
        @State private var apart = 0.0

        var body: some View {
            VStack {
                // NOTHING in this closure reads: the bar is a channel, and both
                // readings are written by an engine sampling it on the host's own
                // frames. So this stays at one build while the numbers move on
                // every frame.
                DebugInfoLabel()

                // The bar: one driven property, and the host moves it.
                ZStack {
                    Text("")
                }
                .style(.card)
                .width($width)
                .height(28)
                .background(Palette.accent)
                .shape(.roundedRectangle(8))
                .lineWidth(0)
                .alignment(horizontal: .start)

                // The two readings, off ONE sample the engine is handed:
                // `destination` is where the host is taking the value and `value`
                // where it has got to, both of the same frame. The distance
                // between them is written as it is, and shown on that frame.
                Text($readings)
                    .font(.size(17))
                    .engine(sampling: $width) { _, width in
                        readings = "going to \(Int(width.destination)) — showing \(Int(width.value))"
                        apart = abs(width.destination - width.value)
                        return .wait
                    }

                Text("how far apart the two readings are")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                // The SAME arithmetic drawn: the distance between where the value
                // is going and where it is. It is widest the moment a button is
                // pressed and nought when the bar arrives.
                ZStack {
                    Text("")
                }
                .style(.card)
                .width($apart)
                // A number worked out, not chosen: it stands at once, never animated.
                .motionLaw(.none, for: $apart)
                .height(10)
                .background(Palette.subtle)
                .shape(.roundedRectangle(5))
                .lineWidth(0)
                .alignment(horizontal: .start)

                HStack {
                    // A command goes to the width's channel, which is there
                    // while the bar shows the width.
                    Button("Grow") {
                        try $width.motionChannel?.move(to: 300, .eased(.milliseconds(1600)))
                    }

                    Button("Shrink") {
                        try $width.motionChannel?.move(to: 60, .eased(.milliseconds(1600), curve: .cubicIn))
                    }

                    // Stopping leaves the value where it stands, and the state
                    // takes that as where it is going - so both readings agree again.
                    Button("Stop") { try $width.motionChannel?.stop() }
                }
                .spacing(10)
            }
            .spacing(12)
        }
        """#,
        "DrivenSample": #"""
        // Sources/Samples/Driven/DrivenSample.swift
        /// Which law the buttons send the marker under - ORDINARY state, read
        /// below so the caption can name it, which is what puts this page's build
        /// count next to a value that moves for nothing.
        @State private var slowly = false

        /// Where the marker sits - the value the HOST carries.
        @State private var offset = 0.0

        /// The rail's color, which the HOST carries with no engine at all.
        @State private var tint = Palette.outline

        /// How far the marker has got, in words the engine below writes and the
        /// host shows: no body reads them.
        @State private var percent = "0%"

        /// How far the marker may travel - the rail's width less its own.
        private static let run = 240.0

        var body: some View {
            VStack {
                // WHAT THIS PAGE IS ABOUT, and it takes both halves to say it: the
                // marker crosses and the percentage counts up for no build at all,
                // while the caption below is described from `slowly` - so the only
                // thing that moves this reading is the switch, which it names.
                DebugInfoLabel()

                let law = slowly ? "1600 ms, cubicInOut" : "350 ms, cubicOut"

                ZStack {
                    Grid {
                        Rectangle()
                            .fill($tint)
                            .height(6)
                            .cornerRadius(3)
                            .alignment(vertical: .center)

                        Rectangle()
                            .fill(Palette.brand)
                            .width(20)
                            .height(20)
                            .cornerRadius(10)
                            .alignment(horizontal: .start, vertical: .center)
                            .translationX($offset)
                    }
                    .width(260)
                    .height(28)
                }
                .style(.card)
                .padding(16)
                .background(Palette.well)
                .stroke(.transparent)
                .shape(.roundedRectangle(12))
                .alignment(horizontal: .center)

                // WORDS AN ENGINE WRITES, sampling the same value: before each
                // frame is shown it is handed where the marker HAS GOT TO and
                // writes the percentage, and nothing here reads anything.
                Text($percent)
                    .font(.size(28).weight(.bold))
                    .alignment(horizontal: .center)
                    .engine(sampling: $offset) { _, offset in
                        percent = "\(Int((offset.value / Self.run * 100).rounded()))%"
                        return .wait
                    }

                // Off ordinary state: described again each time the switch is
                // thrown.
                Text("Sent under \(law)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .alignment(horizontal: .center)

                HStack {
                    button("Empty") { try go(to: 0) }
                    button("Half") { try go(to: 0.5) }
                    button("Full") { try go(to: 1) }
                }
                .spacing(8)
                .alignment(horizontal: .center)

                SwitchRow("Take the long way", $slowly)
            }
            .spacing(12)
            // THE LAW BOTH VALUES TRAVEL UNDER, declared for each: the switch
            // gives the next destination its way.
            .motionLaw(Self.law(slowly: slowly), for: $offset)
            .motionLaw(Self.law(slowly: slowly), for: $tint)
        }

        /// The law the switch asks for.
        private static func law(slowly: Bool) -> MotionLaw {
            slowly ? .eased(.milliseconds(1600), curve: .cubicInOut) : .eased(.milliseconds(350), curve: .cubicOut)
        }

        /// One place to be sent to: written, and traveling under the law declared for each value.
        private func go(to place: Double) throws {
            offset = Self.run * place
            tint = place > 0 ? Palette.accent : Palette.outline
        }

        /// One of the buttons, all of which look the same.
        private func button(_ caption: String, _ act: @escaping @MainActor () throws -> Void) -> Button {
            Button(caption, action: act)
        }
        """#,
        "EngineAnimationSample": #"""
        // Sources/Samples/Driven/EngineAnimationSample.swift
        /// Where the dot is going; where it stands frame by frame is the engine's to say.
        @State private var offset = 0.0

        var body: some View {
            VStack {
                Ellipse()
                    .fill(Palette.accent)
                    .width(32)
                    .height(32)
                    .translationX($offset)
                    .alignment(horizontal: .center)

                HStack {
                    Button("Left") { offset = -120 }
                    Button("Center") { offset = 0 }
                    Button("Right") { offset = 120 }
                }
                .spacing(8)
                .alignment(horizontal: .center)
            }
            .spacing(16)
            // THE ENGINE THAT ANIMATES THE STATE, while this view stands.
            .engine(animating: $offset) { cycle, motion in
                // A spring towards the destination, damped by the speed.
                let seconds = cycle.elapsedSeconds
                let pull = (motion.destination - motion.value) * 180 - motion.velocity * 12
                let velocity = motion.velocity + pull * seconds
                let value = motion.value + velocity * seconds

                // Near enough and slow enough, it is there: the engine says so.
                guard abs(motion.destination - value) > 0.5 || abs(velocity) > 1 else {
                    motion.finish()
                    return .wait
                }

                // This frame's place and speed; the host shows it as it comes.
                motion.update(value: value, velocity: velocity)
                return .again
            }
        }
        """#,
        "EngineClock": #"""
        // Sources/Samples/Driven/EngineSample.swift
        /// The reading as it stood when Lap was last pressed - ORDINARY state, so
        /// the same reading that costs nothing driven costs a render here.
        @State private var lap = "-"

        /// What the clock says.
        @State private var reading = "0.0 s"

        /// What the button says.
        @State private var caption = "Start"

        /// Whether the clock is running - ordinary state that no view reads, so
        /// a write to it renders nothing; the engine FOLLOWS it, so a write to it
        /// wakes the engine.
        @State private var running = false   // followed by the engine, read by no view

        /// How long the clock has run, in seconds - the engine's own to
        /// count up, read by no view: the reading is worked out FROM it, so
        /// nothing outside this page ever needs the number itself.
        @State private var elapsed = 0.0   // the engine's own count

        var body: some View {
            VStack {
                // What says the clock below ticks without a render: nothing in
                // this closure reads the running time, so it stands at one build
                // while the digits change ten times a second. Lap is what says
                // the reading can move at all - it is read here.
                DebugInfoLabel()

                ZStack {
                    // Off a driven state: written ten times a second, never described.
                    Text($reading)
                        .font(.size(44).weight(.bold))
                        .textAlignment(horizontal: .center)
                        .alignment(horizontal: .center)
                }
                .style(.card)
                .padding(horizontal: 24, vertical: 16)
                .background(Palette.well)
                .stroke(.transparent)
                .shape(.roundedRectangle(12))
                .alignment(horizontal: .center)

                // Off state: the same reading, described every time it lands.
                Text("Lap: \(lap)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .alignment(horizontal: .center)

                HStack {
                    Button($caption) {
                        running.toggle()
                        caption = running ? "Stop" : "Start"
                    }

                    button("Lap") { lap = reading }

                    button("Reset") {
                        running = false
                        caption = "Start"
                        elapsed = 0
                        reading = "0.0 s"
                        // The one write here that IS described, and the one that
                        // costs this button its render.
                        lap = "-"
                    }
                }
                .spacing(8)
                .alignment(horizontal: .center)
            }
            .spacing(12)
            .engine(tracking: $running) { cycle in
                guard running else { return .wait }

                elapsed += cycle.elapsedSeconds

                let tenths = Int(elapsed * 10)
                reading = "\(tenths / 10).\(tenths % 10) s"

                return .again
            }
        }

        /// The buttons whose caption is their own rather than a driven state's.
        private func button(_ caption: String, _ act: @escaping @MainActor () throws -> Void) -> Button {
            Button(caption, action: act)
        }
        """#,
        "EngineOrder": #"""
        // Sources/Samples/Driven/EngineSample.swift
        /// How many times Tap was pressed - followed by both engines, read by no view.
        @State private var taps = 0

        /// The count the first engine keeps - its own, read by no view.
        @State private var count = 0

        /// What each engine says - driven words, written without a render.
        @State private var counted = "Counted 0"
        @State private var seen = "Words saw 0"

        /// Whether the words' engine runs before the count's. A render reads it,
        /// and each render hands both engines their priorities again.
        @State private var wordsFirst = false

        var body: some View {
            VStack {
                Text($counted)
                    .accessibilityIdentifier("engine.counted")

                Text($seen)
                    .accessibilityIdentifier("engine.seen")

                Toggle("Words first", isOn: $wordsFirst).kind(.switch)
                    .accessibilityIdentifier("engine.words.first")

                Button("Tap") { taps += 1 }
                    .accessibilityIdentifier("engine.tap")
            }
            .spacing(12)
            // Counts the taps.
            .engine(following: $taps, priority: 0) { _ in
                count = taps
                counted = "Counted \(count)"
            }
            // Says what the count is when it runs: after the count's engine, this
            // tap's; before it, the last one's.
            .engine(following: $taps, priority: wordsFirst ? -1 : 1) { _ in
                seen = "Words saw \(count)"
            }
        }
        """#,
        "EnvironmentSample": #"""
        // Sources/Samples/Environment/EnvironmentSample.swift
        /// Who is signed in - the object a whole branch shares. Its properties are
        /// `@State`, so a write to one rebuilds exactly the views that READ it.
        @MainActor
        private final class Session {
            @State var name = "guest"
            @State var visits = 0
        }

        /// Reads the session - resolved by TYPE from the nearest `.environment` above,
        /// no initializer argument anywhere on the way down.
        private struct VisitBadge: View {
            @Environment var session: Session

            var body: some View {
                VStack {
                    // The session is read in THIS closure, so a write to it builds
                    // this closure and nothing above it.
                    DebugInfoLabel()

                    Text("\(session.name) - \(session.visits) visit(s)")
                        .font(.size(17))
                        .textAlignment(horizontal: .center)
                }
                .spacing(2)
            }
        }

        /// Writes through the environment: `session.$name` is the provided object's
        /// own state for the name, handed to the TextField whole - typing lands on it and
        /// rebuilds the badge, which reads `name`.
        private struct NameEditor: View {
            @Environment var session: Session

            var body: some View {
                TextField(session.$name)
                    .accessibilityIdentifier("environment.name")
                    .accessibilityLabel("Signed-in name")
                    .placeholder("Signed-in name")
            }
        }

        @State private var session = Session()
        @State private var preview = Session()

        var body: some View {
            VStack {
                // The provider hands a reference on and reads no property of it,
                // so a write in the object is none of this closure's business.
                DebugInfoLabel()

                VStack {
                    VisitBadge()

                    Button("Visit again") { session.visits += 1 }
                        .alignment(horizontal: .center)

                    NameEditor()
                }
                .environment(session)
                .spacing(12)

                VisitBadge()
                    .environment(preview)
            }
            .spacing(14)
        }
        """#,
        "Explanations": #"""
        // Sources/Samples/Navigation/PopoverSample.swift
        @State private var explained: String?

        var body: some View {
            HStack {
                Button("Sync") { explained = "Sync keeps your mail the same on every device." }
                Button("Backup") { explained = "Backup saves a copy of your mail every night." }
            }
            .spacing(10)
            .alignment(horizontal: .start)
            .popover(item: $explained) { words in
                Text(words).width(220).padding(16)
            }
        }
        """#,
        "FilesSample": #"""
        // Sources/Samples/Navigation/FilesSample.swift
        @Environment(\.window) private var window
        @Environment(\.application) private var application
        @State private var words = "Words to keep"
        @State private var saved: ChosenFile?
        @State private var answer = "nothing opened or saved yet"
        @State private var dropping = false
        @State private var writing = false

        var body: some View {
            VStack {
                TextEditor($words)
                    .height(96)

                // One write at a time: neither button acts while the other's write runs.
                Button("Save…", policy: .ignoreWhileRunning, action: saveToNewFile)
                    .isEnabled(!writing)

                Button("Update saved file", policy: .ignoreWhileRunning, action: updateSavedFile)
                    .isEnabled(!writing && saved != nil)

                // No file longer than 1 KB is read whole: one byte past it says it is longer.
                Button("Open…", policy: .ignoreWhileRunning) {
                    let text = FileType("Text", extensions: ["txt", "md"])
                    guard let file = try await window.openFile(types: [text]) else {
                        return answer = "cancelled"
                    }
                    let start = try await file.read(atMost: 1025)
                    guard start.count <= 1024 else { return answer = "\(file.name) is longer than 1 KB" }
                    words = String(decoding: start, as: UTF8.self)
                    answer = "opened \(file.name)"
                }

                // The system opens it in the application it gives its kind.
                Button("Launch the saved file", policy: .ignoreWhileRunning) { if let saved { try await saved.launch() } }
                    .isEnabled(saved != nil)

                Button("Launch swift.org", policy: .ignoreWhileRunning) { try await application.launch("https://www.swift.org") }

                // A text file dragged from the system onto it is read into the editor.
                ZStack {
                    Text(dropping ? "let go to read it" : "Drop a text file here")
                        .font(.size(15))
                        .textAlignment(horizontal: .center)
                        .padding(20)
                }
                .stroke(dropping ? Palette.accent : Palette.outline)
                .lineWidth(dropping ? 2 : 1)
                .shape(.roundedRectangle(10))
                .onDragEntered { dropping = true }
                .onDragExited { dropping = false }
                .onDropped(files: [FileType("Text", extensions: ["txt", "md"])], policy: .waitForPrevious) { files in
                    dropping = false
                    let start = try await files[0].read(atMost: 1025)
                    guard start.count <= 1024 else { return answer = "\(files[0].name) is longer than 1 KB" }
                    words = String(decoding: start, as: UTF8.self)
                    answer = "dropped \(files[0].name)"
                }

                Text(answer)
                    .font(.size(17))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        // The contents go first; nil is a cancel, which keeps the file saved before.
        private func saveToNewFile() async throws {
            writing = true
            defer { writing = false }
            let text = FileType("Text", extensions: ["txt"])
            guard let file = try await window.saveFile(Array(words.utf8), name: "Note", types: [text]) else {
                return answer = "cancelled"
            }
            saved = file
            answer = "saved as \(file.name)"
        }

        // The words written now go to the file saved before; a later edit stays unsaved.
        private func updateSavedFile() async throws {
            guard let target = saved else { return }
            writing = true
            defer { writing = false }
            let snapshot = words
            do {
                try await target.replaceContents(Array(snapshot.utf8))
                guard saved == target else { return }
                answer = words == snapshot ? "Saved" : "Newer edits are still unsaved"
            } catch DocumentWriteError.outcomeUnknown {
                answer = "Check the file before trying again"
            } catch {
                answer = "Use Save… to choose a destination"
            }
        }
        """#,
        "FollowsAFinger": #"""
        // Sources/Samples/Shapes/CanvasSample.swift
        @State private var trail: [Point] = []

        // Where a finger went, drawn where it went: the canvas hears it as
        // every view does - pressed, then the pan's `at` - in its own
        // coordinates, which is what the instructions use.
        var body: some View {
            VStack {
                // The trail is read by the drawing, so every report the
                // finger makes builds this closure and draws again.
                DebugInfoLabel()

                // The outline is the canvas's own edge, and nothing is
                // drawn past it.
                Canvas {
                    Draw.strokeColor(Palette.outline)
                    Draw.lineWidth(1)
                    Draw.strokeRoundedRectangle(x: 1, y: 1, width: 268, height: 118, cornerRadius: 8)

                    Draw.fillColor(Palette.accent)
                    for point in trail {
                        Draw.fillEllipse(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                    }
                }
                .width(270)
                .height(120)
                .alignment(horizontal: .center)
                .onPointerPressed { trail = [$0] }
                .onPanUpdated { pan in trail = Array((trail + [pan.at]).suffix(120)) }

                Button("Clear") { trail = [] }
                    .alignment(horizontal: .center)
                    .isEnabled(!trail.isEmpty)
            }
            .spacing(12)
        }
        """#,
        "FollowsState": #"""
        // Sources/Samples/Shapes/CanvasSample.swift
        @State private var bars = [0.4, 0.75, 0.3, 0.95, 0.6]

        var body: some View {
            VStack {
                // The bars are read by the drawing below, so changing
                // one builds this closure - which is what redraws it.
                DebugInfoLabel()

                Canvas {
                    for (index, value) in bars.enumerated() {
                        let height = value * 90
                        let x = Double(index) * 44

                        Draw.fillColor(Palette.accent)
                        Draw.fillRoundedRectangle(
                            x: x, y: 100 - height, width: 32, height: height, cornerRadius: 4)

                        Draw.textColor(Palette.text)
                        Draw.fontSize(11)
                        Draw.text(
                            "\(Int(value * 100))", x: x, y: 104, width: 32, height: 14,
                            horizontalAlignment: .center)
                    }
                }
                .height(120)

                Button("Different numbers") { bars = bars.map { _ in Double.random(in: 0.15...1) } }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "FontSample": #"""
        // Sources/Samples/Text/FontSample.swift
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
        """#,
        "FormKeepingItsHandle": #"""
        // Sources/Samples/State/ControlSample.swift
        @State private var form = SearchForm()
        @State private var shown = true
        @State private var says = "Begin editing, hide the field, begin again."

        var body: some View {
            VStack {
                Toggle("Show the field", isOn: $shown).kind(.switch)
                    .accessibilityIdentifier("control.form.shown")

                if shown {
                    TextField(form.$query)
                        .accessibilityIdentifier("control.form.field")
                        .placeholder("Search")
                        .control(form.queryField)
                }

                // The model calls through the handle it keeps; the view only pins it.
                Button("Begin editing", policy: .ignoreWhileRunning, action: beginEditing)
                    .accessibilityIdentifier("control.form.begin")

                Text(says)
                    .accessibilityIdentifier("control.form.says")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func beginEditing() async throws {
            do {
                says = try await form.beginEditing() ? "The form's field has the keyboard." : "Declined."
            } catch {
                says = "\(error)"
            }
        }

        /// A form: its words, and the handle of the field showing them.
        @MainActor
        private final class SearchForm {
            @State var query = ""
            @State private var editor = Control<TextField>()

            /// The handle the form's view pins on its field.
            var queryField: Control<TextField> { editor }

            func beginEditing() async throws -> Bool {
                try await editor.focus()
            }
        }
        """#,
        "FoundationProbeSample": #"""
        // Sources/Samples/DateTime/FoundationProbeSample.swift
        import Foundation

        #if canImport(Android)
        import Android
        #endif

        @Environment(\.locale) private var locale
        @Environment(\.application) private var application
        @State private var rows: [(String, String)] = []

        var body: some View {
            VStack {
                // The probe's answers are read here, so running it builds this
                // closure once.
                DebugInfoLabel()

                ForEach(rows, id: \.0) { row in
                    VStack {
                        Text(row.0)
                            .font(.size(11))
                            .textColor(Palette.subtle)

                        Text(row.1)
                            .font(.size(15))
                    }
                    .spacing(1)
                }
            }
            .spacing(10)
            .onCreated {
                let hostZone = locale.timeZone?.identifier ?? ""

                #if canImport(Android)
                // Android's tz database is packed in a format Foundation cannot
                // read, so the current zone comes up GMT. The TZ variable is read
                // before any detection, and ICU's own tzdata answers for the named
                // zone - the host says where the device is, once, before the first
                // TimeZone use.
                setenv("TZ", hostZone, 1)
                #endif

                var found: [(String, String)] = []
                found.append(("Host locale.timeZone", hostZone))

                let now = Date()
                let zone = TimeZone.current
                found.append(("TimeZone.current",
                    "\(zone.identifier), \(offsetText(zone.secondsFromGMT(for: now)))"))

                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = zone
                let parts = calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute, .second], from: now)
                found.append(("Calendar, local time",
                    "\(parts.year ?? 0)-\(pad(parts.month))-\(pad(parts.day)) "
                    + "\(pad(parts.hour)):\(pad(parts.minute)):\(pad(parts.second))"))

                let host = try await application.clock.now()
                found.append(("Host application.clock.now()", host.text))

                found.append(("ISO8601Format", now.ISO8601Format()))

                if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) {
                    let t = calendar.dateComponents([.year, .month, .day], from: tomorrow)
                    found.append(("Calendar, +1 day",
                        "\(t.year ?? 0)-\(pad(t.month))-\(pad(t.day))"))
                }

                let january = calendar.date(from: DateComponents(year: 2026, month: 1, day: 15))
                found.append(("Offset on 2026-01-15",
                    january.map { offsetText(zone.secondsFromGMT(for: $0)) } ?? "no date"))

                // Whether the tz DATABASE is readable at all, apart from whether
                // the current zone was detected - the difference between "zones do
                // not work" and "the host has to say which zone, once". The zone
                // asked for is the one the HOST named, not one written down here:
                // the question is the same wherever the machine is, and a literal
                // would only ask it about somebody else's city.
                if let named = TimeZone(identifier: hostZone) {
                    let winter = january.map { offsetText(named.secondsFromGMT(for: $0)) } ?? "no date"
                    found.append(("TimeZone(\"\(hostZone)\")",
                        "\(offsetText(named.secondsFromGMT(for: now))) now, \(winter) in January"))
                } else {
                    found.append(("TimeZone(\"\(hostZone)\")", "nil - the identifier is unknown here"))
                }

                found.append(("Locale.current", Locale.current.identifier))

                let json = (try? JSONEncoder().encode(["probe": 1])) ?? Data()
                found.append(("JSONEncoder", String(decoding: json, as: UTF8.self)))

                for row in found { print("FOUNDATION-PROBE \(row.0): \(row.1)") }
                rows = found
            }
        }

        private func pad(_ value: Int?) -> String {
            let v = value ?? 0
            return v < 10 && v >= 0 ? "0\(v)" : "\(v)"
        }

        private func offsetText(_ seconds: Int) -> String {
            let sign = seconds < 0 ? "-" : "+"
            let h = abs(seconds) / 3600
            let m = (abs(seconds) % 3600) / 60
            return "GMT\(sign)\(pad(h)):\(pad(m))"
        }
        """#,
        "FrameStages": #"""
        // Sources/Samples/Layout/GeometryReaderSample.swift
        @State private var placed = Rect(x: 0, y: 0, width: 0, height: 0)
        @State private var drawn = Rect(x: 0, y: 0, width: 0, height: 0)

        @State private var larger = false
        @State private var far = false

        // THE SAME VIEW, ASKED ONCE through its handle: both rectangles, and how
        // it is drawn at that moment.
        @State private var card = Control<Rectangle>()
        @State private var asked = "asked · -"

        var body: some View {
            VStack {
                VStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(8)
                        .width(80)
                        .height(48)
                        // A TRANSFORM: it moves what is drawn, never the layout.
                        .scale(larger ? 1.4 : 1)
                        // THE LAYOUT'S OWN: the stack carries the card across.
                        .alignment(horizontal: far ? .end : .start)
                        // ONE VIEW, TWO RECTANGLES, a state each: where its layout
                        // puts it, and the rectangle around what is drawn of it.
                        .samples(\.layoutFrame, into: $placed)
                        .samples(\.presentationFrame, into: $drawn)
                        .control(card)
                        .accessibilityIdentifier("stages.card")
                }
                // Slow enough to read the numbers on the way.
                .motionLaw(.eased(.milliseconds(1200)))
                .padding(24)
                .background(Palette.selected)

                SwitchRow("Larger", $larger)
                SwitchRow("At the far end", $far)

                Text($placed.convert { "layout · \(Self.words($0))" })
                    .accessibilityIdentifier("stages.layout")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Text($drawn.convert { "drawn · \(Self.words($0))" })
                    .accessibilityIdentifier("stages.drawn")
                    .font(.size(13))
                    .textColor(Palette.brand)
                    .textAlignment(horizontal: .center)

                // ONE READING, where the two above follow: pressed while the
                // card moves, it says where the movement has got it to.
                Button("Ask once", policy: .ignoreWhileRunning, action: askOnce)
                    .accessibilityIdentifier("stages.ask")

                Text($asked)
                    .accessibilityIdentifier("stages.asked")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func askOnce() async throws {
            let sample = try await card.presentationSample()
            asked = "asked · \(Self.words(sample.presentationFrame)) at \(Int((sample.scaleX * 100).rounded()))%"
        }

        /// A rectangle in whole points: its corner, then its size.
        static func words(_ rect: Rect) -> String {
            "\(Int(rect.x.rounded())), \(Int(rect.y.rounded())) · \(Int(rect.width.rounded())) × \(Int(rect.height.rounded()))"
        }
        """#,
        "Gallery.Looks": #"""
        // Sources/Gallery/Looks.swift
        /// What one surface of the gallery is made of - its bars, its window, its
        /// sidebar, its sidebar sliding over the page.
        enum SurfaceMaterial: String, CaseIterable, Codable {
            /// The platform's own.
            case platform

            /// Nothing: what stands behind shows through, sharp.
            case clear

            /// A blur: what stands behind shows through, blurred.
            case blur

            /// A blur in a light tint of the gallery's color.
            case tintedBlur

            /// The platform's glass: what stands behind bent and lit through it.
            case glass

            /// The platform's glass in a tint of the gallery's color.
            case tintedGlass

            /// The gallery's color.
            case color

            /// The gallery's gradient, violet into orange - offered for the bars.
            case gradient

            /// What the Appearance sample calls it.
            var name: String {
                switch self {
                case .platform: return "The platform's own"
                case .clear: return "Clear"
                case .blur: return "Blur"
                case .tintedBlur: return "Blur, tinted"
                case .glass: return "Glass"
                case .tintedGlass: return "Glass, tinted"
                case .color: return "Color"
                case .gradient: return "Gradient"
                }
            }

            /// The materials `surface` offers: the gradient on the bars alone.
            static func offered(on surface: GallerySurface) -> [SurfaceMaterial] {
                surface == .bar ? allCases : allCases.filter { $0 != .gradient }
            }

            /// Whether the surface shows a blur.
            var showsBlur: Bool {
                self == .blur || self == .tintedBlur
            }

            /// Whether the surface shows a color.
            var showsColor: Bool {
                self == .tintedBlur || self == .tintedGlass || self == .color
            }
        }

        /// One surface's look: what it is made of, in which color, how thick a blur.
        struct SurfaceLook: Equatable {
            var material: SurfaceMaterial
            var color: AccentChoice
            var blur: Blur

            /// The blurs offered, thinnest first.
            static let blurs: [Blur] = [.ultraThin, .thin, .regular, .thick, .ultraThick]

            /// Where `blur` stands among the blurs offered - a thick one where it is none of them.
            static func place(of blur: Blur) -> Int {
                blurs.firstIndex(of: blur) ?? 3
            }

            /// The platform's own surface - the gallery's own color, or a thick
            /// blur, once one is chosen.
            static let platform = SurfaceLook(material: .platform, color: .gallery, blur: .thick)

            /// The gallery's own color for the part it paints.
            static let galleryOwn = SurfaceLook(material: .color, color: .gallery, blur: .thick)

            /// Bars that paint nothing: what stands behind them shows.
            static let clear = SurfaceLook(material: .clear, color: .gallery, blur: .thick)

            /// The words on a bar of this look: the brand's on the gallery's color
            /// where it carries none of the theme's, the theme's on anything else it
            /// paints or lets through; nil on the platform's own.
            var barWords: Color? {
                switch material {
                case .platform: return nil
                case .color: return color.carriesThemesWords ? Palette.text : Palette.onBrand
                case .gradient: return Palette.onBrand
                default: return Palette.text
                }
            }

            /// The material `surface` is: its blur where it is one, tinted in its
            /// color - the system's accent being `system` - where it is tinted, the
            /// color where it is one; nil for the platform's own.
            func material(system: Color, for surface: GallerySurface) -> Material? {
                switch material {
                case .platform: return nil
                case .clear: return .color(.transparent)
                case .blur: return .blur(blur)
                case .tintedBlur: return .blur(blur.tint(color.tint(system: system, for: surface)))
                case .glass: return .glass(.regular)
                case .tintedGlass: return .glass(.regular.tint(color.tint(system: system, for: surface)))
                case .color: return .color(color.color(system: system, for: surface))
                case .gradient: return .gradient(Palette.identity)
                }
            }
        }

        /// The look the gallery wears in one theme: its bars, and what its window, its
        /// sidebar and its sidebar sliding over the page are made of. A scene keeps
        /// each of its fields under a key of its own (SessionAppearance).
        struct ThemeLook: Equatable {
            var bars: SurfaceLook
            var window: SurfaceLook
            var sidebar: SurfaceLook
            var sidebarOverlay: SurfaceLook

            init(bars: SurfaceLook, window: SurfaceLook, sidebar: SurfaceLook, sidebarOverlay: SurfaceLook) {
                (self.bars, self.window, self.sidebar, self.sidebarOverlay) = (bars, window, sidebar, sidebarOverlay)
            }

            /// The light theme's look the gallery opens in: clear bars, and the
            /// platform's own window and sidebar - on the Mac the sidebar the
            /// platform's glass.
            static var light: ThemeLook {
                #if APPKIT
                let sidebar = SurfaceLook(material: .glass, color: .gallery, blur: .thick)
                #else
                let sidebar = SurfaceLook.platform
                #endif
                return ThemeLook(bars: .clear, window: .platform, sidebar: sidebar, sidebarOverlay: .platform)
            }

            /// The dark theme's look the gallery opens in: on Windows a window of the
            /// desktop blurred in the gallery's violet, its sidebar letting it
            /// through, and over the page the page blurred in the same violet; on
            /// the Mac a thick blur of the desktop in the gallery's own color, made
            /// from that window, its sidebar the platform's glass in it; on the iPad
            /// and the iPhone those colors, the sidebar the same glass beside the
            /// page and over it; on the Web, GNOME and Android - which blur nothing
            /// behind a window - those colors, whole.
            static var dark: ThemeLook {
                #if WINUI
                let violet = SurfaceLook(material: .tintedBlur, color: .violet, blur: .thick)
                return ThemeLook(
                    bars: SurfaceLook(material: .platform, color: .violet, blur: .thick), window: violet, sidebar: .platform,
                    sidebarOverlay: violet)
                #elseif APPKIT
                let glass = SurfaceLook(material: .tintedGlass, color: .gallery, blur: .thick)
                return ThemeLook(
                    bars: .clear, window: SurfaceLook(material: .tintedBlur, color: .gallery, blur: .thick), sidebar: glass,
                    sidebarOverlay: glass)
                #elseif UIKIT
                let glass = SurfaceLook(material: .tintedGlass, color: .gallery, blur: .thick)
                return ThemeLook(bars: .clear, window: .galleryOwn, sidebar: glass, sidebarOverlay: glass)
                #else
                return ThemeLook(bars: .clear, window: .galleryOwn, sidebar: .galleryOwn, sidebarOverlay: .galleryOwn)
                #endif
            }

        }


        // Sources/Styles/GallerySurface.swift
        /// A part of the gallery a color paints - each has a color of the gallery's
        /// own, made to sit with the platform's look.
        enum GallerySurface {
            case bar, window, sidebar, sidebarOverlay

            /// The gallery's own color for this part, in each theme: in the dark,
            /// the colors its Windows window wears in the gallery's violet acrylic -
            /// the window, the bar a breath lighter, the sidebar and the menu over the
            /// page as dark as a list of samples on it (`Palette.shade`).
            var own: Color {
                switch self {
                case .bar: Color(light: Color(hex: 0xEFEBFA), dark: Color(hex: 0x2E255A))
                case .window: Color(light: Color(hex: 0xF7F5FC), dark: Color(hex: 0x2A2154))
                case .sidebar: Color(light: Color(hex: 0xEEEBF6), dark: Color(hex: 0x221A43))
                case .sidebarOverlay: Color(light: Color(hex: 0xF7F5FC), dark: Color(hex: 0x221A43))
                }
            }
        }
        """#,
        "Gallery.SessionAppearance": #"""
        // Sources/Gallery/SessionAppearance.swift
        /// The kinds of window the galleries' scene opens beside its gallery windows -
        /// each a window of that scene. See `GalleryScene`.
        extension WindowKind where Value == Void {
            /// The window that chooses the gallery's font.
            static let fonts = WindowKind("gallery.fonts")

            /// The window that chooses the gallery's accent.
            static let colors = WindowKind("gallery.colors")
        }

        extension WindowKind where Value == Int {
            /// A window per swatch number - one kind, a window for each value.
            static let swatch = WindowKind("gallery.swatch")
        }

        /// What the galleries' scene KEEPS with itself - handed back with it when the
        /// system restores the application's windows, so the galleries come back in the
        /// font and the color they were left in.
        extension SceneKey where Value == String {
            /// The font the gallery's preview is set in.
            static let font = SceneKey("gallery.font")
        }

        extension SceneKey where Value == Bool {
            /// Whether the light theme's look is the user's own composition, and the dark's.
            static let lightComposed = SceneKey("gallery.look.light.composed")
            static let darkComposed = SceneKey("gallery.look.dark.composed")
        }

        extension SceneKey where Value == SurfaceMaterial {
            /// What each surface of each theme is made of.
            static let lightBarsMaterial = SceneKey("gallery.look.light.bars.material")
            static let lightWindowMaterial = SceneKey("gallery.look.light.window.material")
            static let lightSidebarMaterial = SceneKey("gallery.look.light.sidebar.material")
            static let lightSidebarOverlayMaterial = SceneKey("gallery.look.light.sidebarOverlay.material")
            static let darkBarsMaterial = SceneKey("gallery.look.dark.bars.material")
            static let darkWindowMaterial = SceneKey("gallery.look.dark.window.material")
            static let darkSidebarMaterial = SceneKey("gallery.look.dark.sidebar.material")
            static let darkSidebarOverlayMaterial = SceneKey("gallery.look.dark.sidebarOverlay.material")
        }

        extension SceneKey where Value == AccentChoice {
            /// The color each surface of each theme wears.
            static let lightBarsColor = SceneKey("gallery.look.light.bars.color")
            static let lightWindowColor = SceneKey("gallery.look.light.window.color")
            static let lightSidebarColor = SceneKey("gallery.look.light.sidebar.color")
            static let lightSidebarOverlayColor = SceneKey("gallery.look.light.sidebarOverlay.color")
            static let darkBarsColor = SceneKey("gallery.look.dark.bars.color")
            static let darkWindowColor = SceneKey("gallery.look.dark.window.color")
            static let darkSidebarColor = SceneKey("gallery.look.dark.sidebar.color")
            static let darkSidebarOverlayColor = SceneKey("gallery.look.dark.sidebarOverlay.color")
        }

        extension SceneKey where Value == Int {
            /// How thick a blur each surface of each theme is - its place in `SurfaceLook.blurs`.
            static let lightBarsBlur = SceneKey("gallery.look.light.bars.blur")
            static let lightWindowBlur = SceneKey("gallery.look.light.window.blur")
            static let lightSidebarBlur = SceneKey("gallery.look.light.sidebar.blur")
            static let lightSidebarOverlayBlur = SceneKey("gallery.look.light.sidebarOverlay.blur")
            static let darkBarsBlur = SceneKey("gallery.look.dark.bars.blur")
            static let darkWindowBlur = SceneKey("gallery.look.dark.window.blur")
            static let darkSidebarBlur = SceneKey("gallery.look.dark.sidebar.blur")
            static let darkSidebarOverlayBlur = SceneKey("gallery.look.dark.sidebarOverlay.blur")
        }

        /// A color a gallery wears - on its bars, or behind its pages, where its look
        /// asks for one.
        enum AccentChoice: String, CaseIterable, Codable {
            case gallery
            case system
            case violet
            case teal
            case coral
            case graphite

            /// The gallery's own colors, without the system's accent.
            static let own: [AccentChoice] = [.violet, .teal, .coral, .graphite]

            /// What the Colors window calls it.
            var name: String {
                switch self {
                case .gallery: return "The gallery's own"
                case .system: return "The system's accent"
                case .violet: return "Violet"
                case .teal: return "Teal"
                case .coral: return "Coral"
                case .graphite: return "Graphite"
                }
            }

            /// The color on `surface`, the system's accent being `system` - one in
            /// both themes but the gallery's own, which is made for each part and
            /// theme.
            func color(system: Color, for surface: GallerySurface) -> Color {
                switch self {
                case .gallery: return surface.own
                case .system: return system
                case .violet: return AppColors.violet
                case .teal: return Color(hex: 0x0F766E)
                case .coral: return Color(hex: 0xC2410C)
                case .graphite: return Color(hex: 0x374151)
                }
            }

            /// Whether words on the color are the theme's own rather than white: the
            /// gallery's own colors are as light as the theme.
            var carriesThemesWords: Bool { self == .gallery }

            /// The color laid over a blur - a seventh of an accent, the blur showing
            /// through it; most of the gallery's own, whose blur is its color.
            func tint(system: Color, for surface: GallerySurface) -> Color {
                color(system: system, for: surface).opacity(self == .gallery ? Self.ownTint : 0.15)
            }

            /// How much of the gallery's own color lies over a blur or glass: more on
            /// the iPad and the iPhone, whose glass is grayer, so that their sidebar
            /// wears the Mac's color.
            private static var ownTint: Double {
                #if UIKIT
                0.85
                #else
                0.7
                #endif
            }
        }

        /// What the galleries look like, and how their tool windows stand - stepping
        /// aside for another scene, floating on top.
        ///
        /// Held by the galleries' scene and handed to its gallery windows and to its
        /// Fonts and Colors windows, so the Fonts and Colors windows change every
        /// gallery window at once, with nothing passed between them.
        @MainActor
        final class SessionAppearance {
            /// The font the preview is set in - empty for the platform's own.
            @State(sceneKey: .font) var font = ""

            /// Whether the light theme wears the user's composition, field by field, or the gallery's own look.
            @State(sceneKey: .lightComposed) var lightComposed = false

            /// What each surface of the light theme is made of, in which color, and how thick a blur.
            @State(sceneKey: .lightBarsMaterial)
            var lightBarsMaterial = ThemeLook.light.bars.material
            @State(sceneKey: .lightBarsColor)
            var lightBarsColor = ThemeLook.light.bars.color
            @State(sceneKey: .lightBarsBlur)
            var lightBarsBlur = SurfaceLook.place(of: ThemeLook.light.bars.blur)
            @State(sceneKey: .lightWindowMaterial)
            var lightWindowMaterial = ThemeLook.light.window.material
            @State(sceneKey: .lightWindowColor)
            var lightWindowColor = ThemeLook.light.window.color
            @State(sceneKey: .lightWindowBlur)
            var lightWindowBlur = SurfaceLook.place(of: ThemeLook.light.window.blur)
            @State(sceneKey: .lightSidebarMaterial)
            var lightSidebarMaterial = ThemeLook.light.sidebar.material
            @State(sceneKey: .lightSidebarColor)
            var lightSidebarColor = ThemeLook.light.sidebar.color
            @State(sceneKey: .lightSidebarBlur)
            var lightSidebarBlur = SurfaceLook.place(of: ThemeLook.light.sidebar.blur)
            @State(sceneKey: .lightSidebarOverlayMaterial)
            var lightSidebarOverlayMaterial = ThemeLook.light.sidebarOverlay.material
            @State(sceneKey: .lightSidebarOverlayColor)
            var lightSidebarOverlayColor = ThemeLook.light.sidebarOverlay.color
            @State(sceneKey: .lightSidebarOverlayBlur)
            var lightSidebarOverlayBlur = SurfaceLook.place(of: ThemeLook.light.sidebarOverlay.blur)

            /// Whether the dark theme wears the user's composition, field by field, or the gallery's own look.
            @State(sceneKey: .darkComposed) var darkComposed = false

            /// What each surface of the dark theme is made of, in which color, and how thick a blur.
            @State(sceneKey: .darkBarsMaterial)
            var darkBarsMaterial = ThemeLook.dark.bars.material
            @State(sceneKey: .darkBarsColor)
            var darkBarsColor = ThemeLook.dark.bars.color
            @State(sceneKey: .darkBarsBlur)
            var darkBarsBlur = SurfaceLook.place(of: ThemeLook.dark.bars.blur)
            @State(sceneKey: .darkWindowMaterial)
            var darkWindowMaterial = ThemeLook.dark.window.material
            @State(sceneKey: .darkWindowColor)
            var darkWindowColor = ThemeLook.dark.window.color
            @State(sceneKey: .darkWindowBlur)
            var darkWindowBlur = SurfaceLook.place(of: ThemeLook.dark.window.blur)
            @State(sceneKey: .darkSidebarMaterial)
            var darkSidebarMaterial = ThemeLook.dark.sidebar.material
            @State(sceneKey: .darkSidebarColor)
            var darkSidebarColor = ThemeLook.dark.sidebar.color
            @State(sceneKey: .darkSidebarBlur)
            var darkSidebarBlur = SurfaceLook.place(of: ThemeLook.dark.sidebar.blur)
            @State(sceneKey: .darkSidebarOverlayMaterial)
            var darkSidebarOverlayMaterial = ThemeLook.dark.sidebarOverlay.material
            @State(sceneKey: .darkSidebarOverlayColor)
            var darkSidebarOverlayColor = ThemeLook.dark.sidebarOverlay.color
            @State(sceneKey: .darkSidebarOverlayBlur)
            var darkSidebarOverlayBlur = SurfaceLook.place(of: ThemeLook.dark.sidebarOverlay.blur)

            /// The look the gallery wears in the light theme: the user's composition, or the gallery's own.
            var lightLook: ThemeLook {
                guard lightComposed else { return .light }

                return ThemeLook(
                    bars: SurfaceLook(
                        material: lightBarsMaterial, color: lightBarsColor, blur: SurfaceLook.blurs[lightBarsBlur]),
                    window: SurfaceLook(
                        material: lightWindowMaterial, color: lightWindowColor, blur: SurfaceLook.blurs[lightWindowBlur]),
                    sidebar: SurfaceLook(
                        material: lightSidebarMaterial, color: lightSidebarColor, blur: SurfaceLook.blurs[lightSidebarBlur]),
                    sidebarOverlay: SurfaceLook(
                        material: lightSidebarOverlayMaterial, color: lightSidebarOverlayColor,
                        blur: SurfaceLook.blurs[lightSidebarOverlayBlur]))
            }

            /// The look the gallery wears in the dark theme: the user's composition, or the gallery's own.
            var darkLook: ThemeLook {
                guard darkComposed else { return .dark }

                return ThemeLook(
                    bars: SurfaceLook(
                        material: darkBarsMaterial, color: darkBarsColor, blur: SurfaceLook.blurs[darkBarsBlur]),
                    window: SurfaceLook(
                        material: darkWindowMaterial, color: darkWindowColor, blur: SurfaceLook.blurs[darkWindowBlur]),
                    sidebar: SurfaceLook(
                        material: darkSidebarMaterial, color: darkSidebarColor, blur: SurfaceLook.blurs[darkSidebarBlur]),
                    sidebarOverlay: SurfaceLook(
                        material: darkSidebarOverlayMaterial, color: darkSidebarOverlayColor,
                        blur: SurfaceLook.blurs[darkSidebarOverlayBlur]))
            }

            /// One color on every surface of both themes, which makes both looks the user's composition.
            func wearColor(_ accent: AccentChoice) {
                lightBarsColor = accent
                lightWindowColor = accent
                lightSidebarColor = accent
                lightSidebarOverlayColor = accent
                darkBarsColor = accent
                darkWindowColor = accent
                darkSidebarColor = accent
                darkSidebarOverlayColor = accent
                lightComposed = true
                darkComposed = true
            }

            /// Back to the gallery's own look in a theme, `dark` or not: the next composition starts from it.
            func wearOwnLook(dark: Bool) {
                let own = dark ? ThemeLook.dark : ThemeLook.light
                if !dark {
                    lightComposed = false
                    lightBarsMaterial = own.bars.material
                    lightBarsColor = own.bars.color
                    lightBarsBlur = SurfaceLook.place(of: own.bars.blur)
                    lightWindowMaterial = own.window.material
                    lightWindowColor = own.window.color
                    lightWindowBlur = SurfaceLook.place(of: own.window.blur)
                    lightSidebarMaterial = own.sidebar.material
                    lightSidebarColor = own.sidebar.color
                    lightSidebarBlur = SurfaceLook.place(of: own.sidebar.blur)
                    lightSidebarOverlayMaterial = own.sidebarOverlay.material
                    lightSidebarOverlayColor = own.sidebarOverlay.color
                    lightSidebarOverlayBlur = SurfaceLook.place(of: own.sidebarOverlay.blur)
                }
                if dark {
                    darkComposed = false
                    darkBarsMaterial = own.bars.material
                    darkBarsColor = own.bars.color
                    darkBarsBlur = SurfaceLook.place(of: own.bars.blur)
                    darkWindowMaterial = own.window.material
                    darkWindowColor = own.window.color
                    darkWindowBlur = SurfaceLook.place(of: own.window.blur)
                    darkSidebarMaterial = own.sidebar.material
                    darkSidebarColor = own.sidebar.color
                    darkSidebarBlur = SurfaceLook.place(of: own.sidebar.blur)
                    darkSidebarOverlayMaterial = own.sidebarOverlay.material
                    darkSidebarOverlayColor = own.sidebarOverlay.color
                    darkSidebarOverlayBlur = SurfaceLook.place(of: own.sidebarOverlay.blur)
                }
            }

            /// The look the gallery wears in a theme, `dark` or not.
            func look(dark: Bool) -> ThemeLook {
                dark ? darkLook : lightLook
            }

            /// How the bars' items stand where the host draws them itself: on glass
            /// on the Web, the gallery's own look for them.
            @State var barItemLook = SessionAppearance.ownBarItemLook

            /// Whether the items on the bar at a page's foot stand in a look of their
            /// own, and which.
            @State var footHasItsOwnLook = false
            @State var footItemLook = BarItemLook.rounded

            /// The room between the groups on the bar at a page's foot.
            @State var footGroupSpacing = 8.0

            /// Whether the bars' items stand in the gallery's own style, where the
            /// host draws them itself (`AppStyles.sheet(barsInOwnStyle:)`).
            @State var barsInOwnStyle = false

            /// The gallery's own look for the bars' items: glass on the Web, the
            /// platform's own elsewhere.
            static var ownBarItemLook: BarItemLook {
                #if WEB
                .glass
                #else
                .automatic
                #endif
            }

            /// Whether the Fonts and Colors windows hide while another scene is the
            /// one in front.
            @State var hidesTools = false

            /// Whether the Fonts and Colors windows float above the application's
            /// other windows rather than going under them.
            @State var floatsTools = false
        }
        """#,
        "GalleryApp": #"""
        // Sources/GalleryApp.swift
        /// The gallery application.
        ///
        /// An application is what every scene SHARES - here its styles. The galleries
        /// are one scene, its windows as many as the user opens: see
        /// Gallery/GalleryScene.swift. Every head names it to its host with
        /// `GalleryApp.register()` - Platforms/<Host>.
        public struct GalleryApp: Application {
            /// The application as it runs - where its styles go.
            @Environment(\.application) private var application

            /// What every gallery shares, written as the application is made.
            public init() {
                // The styles a control of the gallery asks for by name. A color in a
                // style follows the theme by itself. See Styles/AppStyles.swift.
                application.styles = AppStyles.sheet

                // On GNOME the gallery opens in the dark theme, the look it wears
                // best there; the Appearance sample turns it back.
                #if GTK
                application.theme = .dark
                #endif
            }

            /// The galleries - launch opens a gallery window, and *File ▸ New Window* one more; the scratchpads; and one
            /// About window for the whole application, in a scene of its own. See `ScenesSample`.
            public var body: some Scene {
                GalleryScene()
                ScratchpadScene()
                AboutScene()
            }
        }
        """#,
        "GalleryContract": #"""
        // Sources/Samples/Interop/GalleryContract.swift
        /// The gallery's own acts and events - the ones with no control behind them.
        ///
        /// A host registers a function or a raise under each name, and this declares
        /// what each one takes, answers and carries, the way the library declares its
        /// own. The names are the APPLICATION's, so they are the same wherever it
        /// runs; what answers them is the host's.
        public enum GalleryContract: ApplicationTier {
            public static let name = "Gallery"

            /// Writes a line to the platform's own log, where its tools read it.
            public static let log = ElementAct<Self, String, Void>("log")

            /// The battery's level, 0 through 1, and whether it is charging.
            public static let batteryLevel = ElementAct<Self, Void, (Double, Bool)>("batteryLevel")

            /// Declared here and registered nowhere: calling it shows what an act no
            /// performer answers does.
            public static let nobody = ElementAct<Self, Void, Void>("nobody")

            /// The battery reported: its level and whether it is charging.
            public static let batteryChanged =
                ElementEvent<Self, (Double, Bool)>("batteryChanged")

            /// The network came or went: whether the internet is reachable.
            public static let connectivityChanged =
                ElementEvent<Self, Bool>("connectivityChanged")

            public static let members: [any ContractMember] = [
                log, batteryLevel, nobody, batteryChanged, connectivityChanged,
            ]
        }
        """#,
        "GalleryLink": #"""
        // Sources/Gallery/GalleryLink.swift
        /// What a gallery link names: `stateui-gallery://sample/tap` - or, on the Web,
        /// the page's address ending `#sample/tap` - is the Tap sample.
        enum GalleryLink {
            /// The sample a link names; nil for a link of anything else.
            static func sample(in address: String) -> String? {
                let parts = address.split(separator: "/", omittingEmptySubsequences: false)
                guard let place = parts.lastIndex(where: { $0 == "sample" || $0.hasSuffix("#sample") }),
                      place + 1 < parts.count
                else { return nil }
                // The id whole, as far as a query or a fragment after it.
                let id = parts[place + 1].prefix { $0 != "?" && $0 != "#" }
                return id.isEmpty ? nil : String(id)
            }

            /// The link to the sample `id`: the Gallery's own scheme, or a fragment of the page on the Web.
            static func sample(_ id: String) -> String {
                #if WEB
                "#sample/\(id)"
                #else
                "stateui-gallery://sample/\(id)"
                #endif
            }
        }
        """#,
        "GalleryScene": #"""
        // Sources/Gallery/GalleryScene.swift
        /// The galleries - a SCENE: as many gallery windows as the user opens, and
        /// the windows they open beside them, all sharing what the scene holds.
        ///
        /// What the scene holds is the gallery's LOOK (`SessionAppearance` - the font and
        /// the accent its Fonts and Colors windows choose), handed to the gallery
        /// windows and to the Fonts and Colors windows: nothing is passed between the
        /// Colors window and the bars it paints.
        /// What one gallery window is doing - where it is, its bar, its log, its
        /// catalog - is that window's own: see Gallery/GalleryWindow.swift.
        struct GalleryScene: Scene {
            /// What every gallery window looks like - kept with the scene. See
            /// SessionAppearance.swift.
            @State private var appearance = SessionAppearance()

            /// The handle of each gallery window's editor, kept by its window. See
            /// WindowEditors.swift.
            @State private var editors = WindowEditors()

            /// The scene's windows: the gallery windows, which launch and *File ▸ New
            /// Window* open; its Fonts and Colors windows, which read the scene's
            /// look and may step aside while another scene is in front or float above
            /// the application's other windows; its inspector; and a swatch per number.
            var body: some Scene {
                let appearance = self.appearance
                let editors = self.editors

                WindowGroup { GalleryWindow(appearance: appearance, editors: editors) }

                Window(.fonts) { FontsPage() }
                    .hidesWhenInactive(appearance.hidesTools)
                    .floatsOnTop(appearance.floatsTools)
                    .environment(appearance)

                Window(.colors) { ColorsPage() }
                    .hidesWhenInactive(appearance.hidesTools)
                    .floatsOnTop(appearance.floatsTools)
                    .environment(appearance)

                Window(.debugInspector) { DebugInspector() }

                WindowGroup(.swatch) { number in SwatchPage(number: number) }

            }
        }
        """#,
        "GalleryWindow": #"""
        // Sources/Gallery/GalleryWindow.swift
        /// One gallery window - launch opens the first, and *File ▸ New Window* one
        /// more. What a window is doing is its own: where it is (`Navigation` - the
        /// section, what is pushed and presented, whether the menu is open), what its
        /// bar says (`WindowBarState`), what it has said about its life (`WindowLog`)
        /// and the catalog of samples it shows. What it looks like is its scene's,
        /// handed to it: every gallery window wears the one look the Fonts and Colors
        /// windows choose.
        ///
        /// Each sample owns its own `@State`, declared on the sample itself - and since
        /// the catalog this window keeps carries the samples, that state survives for
        /// as long as the window does, pushes and pops included. Another gallery
        /// window keeps a catalog of its own.
        struct GalleryWindow: View {
            /// What every gallery window looks like - its scene's. See
            /// SessionAppearance.swift.
            let appearance: SessionAppearance

            /// The editors of every gallery window - its scene's. See
            /// WindowEditors.swift.
            let editors: WindowEditors

            /// Where this window is, and every move it can make. See
            /// Gallery/Navigation.swift.
            @State private var nav = Navigation()

            /// What this window's bar says - written by the Window bar sample.
            @State private var bar = WindowBarState()

            /// What this window has said about its life - its phase, watched by
            /// `WindowPhaseLog` and read by the Lifecycle sample.
            @State private var log = WindowLog()

            /// WHERE THE CATALOG IS KEPT, so that it is built once rather than on
            /// every render - a hundred samples, each holding the window's objects and
            /// bindings that go on reading through to its state.
            @State private var kept = KeptCatalog()

            var body: some View {
                let nav = self.nav
                let appearance = self.appearance
                let bar = self.bar
                let log = self.log
                let editors = self.editors

                return MainPage(
                    catalog: kept.catalog {
                        Catalog(nav: nav, appearance: appearance, bar: bar, log: log, editors: editors)
                    },
                    nav: nav,
                    appearance: appearance,
                    log: log,
                    bar: bar)
            }
        }
        """#,
        "GeometryReaderSample": #"""
        // Sources/Samples/Layout/GeometryReaderSample.swift
        @State private var slot = Rect(x: 0, y: 0, width: 0, height: 0)
        @State private var window = Rect(x: 0, y: 0, width: 0, height: 0)
        @State private var safe = Rect(x: 0, y: 0, width: 0, height: 0)

        @State private var width = 220.0

        // The rectangle read by its key into a state: the first, or the second
        // while the switch says so. A state named is handed it as it is named.
        @State private var first = Rect(x: 0, y: 0, width: 0, height: 0)
        @State private var second = Rect(x: 0, y: 0, width: 0, height: 0)
        @State private var readsSecond = false

        // The width on screen can be between the starting width and the destination.
        @State private var measuredWidth = 0.0

        var body: some View {
            VStack {
                // No measurement is read in these braces: the lines below are
                // handed the states by `$`, so a frame report builds the reader
                // alone and this count stands still.
                DebugInfoLabel()

                // THE PARENT, DRAWN in a gentle tint, because `slot` below is
                // measured against THIS box and the numbers say nothing until
                // there is something on the screen for them to be relative to.
                // It fills the page's width, so narrowing the panel moves its x
                // in towards the middle.
                VStack {
                    Text("the parent")
                        .font(.size(11))
                        .textColor(Palette.brand)

                    // The reader's content is built FROM the measurement, which
                    // is the reader's own @State - each fact its own, so these
                    // words, reading the size alone, stand still as a scroll
                    // moves the reader. The other readings go directly into
                    // the states that supply the captions below.
                    GeometryReader { geometry in
                        Text("\(Int(geometry.size.width)) × \(Int(geometry.size.height))")
                            .font(.size(22).weight(.bold))
                            .textColor(Palette.onAccent)
                            .alignment(horizontal: .center, vertical: .center)
                    }
                    // Driven: the host carries the width, and no render
                    // describes it.
                    .width($width)
                    .height(120)
                    .accessibilityIdentifier("frameReader.panel")
                    .background(Palette.accent)
                    .alignment(horizontal: .center)
                    // Reporting is a modifier on ANY view - one handler per
                    // space. Nothing is measured unless something asks: a view
                    // with no handler and no reading of its frame is not even
                    // subscribed.
                    .samples(\.layoutFrame, into: $slot)
                    .samples(\.layoutFrame[in: .global], into: $window)
                    .samples(\.layoutFrame[in: .safeArea], into: $safe)
                    // Read by its key into a state, with no handler; the text
                    // below is handed the state, so a new size builds nothing.
                    .samples(\.layoutFrame, into: readsSecond ? $second : $first)
                    // ONE NUMBER OF THE FRAME is a key of its own, delivered as
                    // that number changes - a panel moved aside says nothing.
                    .samples(\.layoutFrame.width, into: $measuredWidth)
                }
                .spacing(8)
                .padding(16)
                .background(Palette.selected)

                Slider($width)
                    .accessibilityIdentifier("frameReader.width")
                    .accessibilityLabel("Width")
                    .minimum(140)
                    .maximum(340)

                Toggle("Read the rectangle into the second state", isOn: $readsSecond).kind(.switch)
                    .accessibilityIdentifier("frameReader.second")

                Text(.multi($first, $second).convert { first, second in
                    "first · \(Int(first.width)) × \(Int(first.height))     second · \(Int(second.width)) × \(Int(second.height))"
                })
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Text($measuredWidth.convert { "its width alone · \(Int($0.rounded()))" })
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                // Where the panel sits, in three spaces. The first is against the
                // tinted box above, which is why that box is drawn at all.
                Text($slot.convert { "in its parent · \(Int($0.x)), \(Int($0.y))" })
                    .font(.size(13))
                    .textColor(Palette.brand)
                    .textAlignment(horizontal: .center)

                Text($window.convert { "in the window · \(Int($0.x)), \(Int($0.y))" })
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Text($safe.convert { "in the safe area · \(Int($0.x)), \(Int($0.y))" })
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                // A plain write: the host carries the panel's width and the
                // slider's thumb off the same state, together, and the frame
                // reports say where the panel actually got to.
                Button("Animate the width") { width = width < 240 ? 340 : 140 }
                    .accessibilityIdentifier("frameReader.animate")
                    .alignment(horizontal: .center)
            }
            .spacing(12)
            // HOW THE WIDTH TRAVELS IS SAID ONCE, FOR THE BINDING - not by the
            // panel and not by the slider, which only show it.
            .motionLaw(.eased(.milliseconds(500)), for: $width)
        }
        """#,
        "GridList": #"""
        // Sources/Samples/Collections/ItemsViewSample.swift
        @State private var opened: Int?

        static let hues: [Color] = [.tomato, .orange, .teal, .steelBlue, .purple, .firebrick]

        var body: some View {
            Grid {
                // Columns at least 100 wide: as many as the width holds.
                ItemsView(0..<120) { number in
                    Text("\(number)")
                        .font(.size(15).weight(.bold))
                        .textColor(.white)
                        .textAlignment(horizontal: .center, vertical: .center)
                        .height(72)
                        .background(Self.hues[number % Self.hues.count])
                }
                .layout(.grid(minimumItemWidth: 100, spacing: 8))
                .onItemActivated { opened = $0 }
                .gridRow(0)

                DebugInfoLabel()
                    .gridRow(1)

                Text(opened.map { "Tile \($0) opened." } ?? "Open a tile.")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .gridRow(1)
            }
            .rows(.fill, .automatic)
            .rowSpacing(10)
        }
        """#,
        "GridPlacement": #"""
        // Sources/Samples/Layout/GridSample.swift
        @State private var wideSecondColumn = true

        var body: some View {
            VStack {
                // `wideSecondColumn` is read here, so flipping its switch builds
                // this closure - and the cells cross to their new places.
                DebugInfoLabel()

                Grid {
                    // One cell down the whole left side, beside two that stay in
                    // a row each.
                    GridCell(text: "Column 0, Rows 0 and 1", color: Color(hex: 0xE53935))
                        .gridRowSpan(2)

                    GridCell(text: "Column 1, Row 0", color: Color(hex: 0x1E88E5))
                        .gridColumn(1)

                    GridCell(text: "Column 1, Row 1", color: Color(hex: 0x8E24AA))
                        .gridRow(1)
                        .gridColumn(1)

                    GridCell(text: "Row 2, spanning both columns", color: Color(hex: 0xF4511E))
                        .gridRow(2)
                        .gridColumnSpan(2)
                }
                .rows(.fixed(64, count: 2), .automatic)
                .columns(.fill, .proportional(wideSecondColumn ? 2 : 1))
                .rowSpacing(10)
                .columnSpacing(10)

                // Changing a definition patches the grid in place: the cells keep
                // their controls and only the column widths move.
                SwitchRow("Second column twice as wide", $wideSecondColumn)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// One colored cell, composed rather than built inline - and placed with
        /// `.gridRow`, `.gridColumn` and the spans like any other view.
        private struct GridCell: View {
            let text: String
            let color: Color

            var body: some View {
                Text(text)
                    .font(.size(12))
                    .textColor(.white)
                    .background(color)
                    .padding(8)
                    .textAlignment(horizontal: .center, vertical: .center)
            }
        }
        """#,
        "GroupedList": #"""
        // Sources/Samples/Collections/ItemsViewSample.swift
        @State private var counts = true

        struct Shelf {
            let name: String
            let items: [String]
        }

        static let shelves = [
            Shelf(name: "Fruit", items: ["Apple", "Pear", "Plum", "Cherry", "Quince", "Apricot"]),
            Shelf(name: "Vegetables", items: ["Leek", "Carrot", "Parsnip", "Beetroot", "Celery"]),
            Shelf(name: "Bakery", items: ["Rye loaf", "Bagel", "Croissant", "Pretzel"]),
            Shelf(name: "Dairy", items: ["Butter", "Kefir", "Cheddar", "Quark", "Cream", "Yoghurt"]),
            Shelf(name: "Pantry", items: ["Rice", "Lentils", "Flour", "Oats", "Honey", "Salt"]),
            Shelf(name: "Drinks", items: ["Water", "Tea", "Coffee", "Juice"]),
        ]

        var body: some View {
            Grid {
                SwitchRow("Counts", $counts)
                    .gridRow(0)

                // A section per shelf, known by its name.
                ItemsView(sections: Self.shelves.map { (shelf: Shelf) -> ItemsSection<String> in
                    let section = ItemsSection(shelf.items) { item in
                        Text(item)
                            .font(.size(14))
                            .padding(horizontal: 14, vertical: 10)
                    }
                    .id(shelf.name)
                    .header {
                        Text(shelf.name)
                            .font(.size(12).weight(.bold))
                            .textColor(Palette.subtle)
                            .padding(horizontal: 14, vertical: 8)
                            .background(Palette.raised)
                    }

                    return counts
                        ? section.footer {
                            Text("\(shelf.items.count) items")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                                .padding(horizontal: 14, vertical: 6)
                        }
                        : section
                })
                .gridRow(1)

                DebugInfoLabel()
                    .gridRow(2)
                    .alignment(horizontal: .end)
            }
            .rows(.automatic, .fill, .automatic)
            .rowSpacing(10)
        }
        """#,
        "GrowingWords": #"""
        // Sources/Samples/Layout/LivingLayoutSample.swift
        @State private var long = false
        @State private var bold = false
        @State private var wide = false

        var body: some View {
            VStack {
                // The longer words show at once, laid out where the box is
                // going; the box grows around them and cuts them on the way.
                Button(long ? "Show every detail" : "Details") { long.toggle() }
                    .alignment(horizontal: .center)

                // Made bold, the words need more room: they stand on one line
                // the whole way while their box grows to it.
                Text("A caption made bold")
                    .font(.size(15).weight(bold ? .bold : .regular))
                    .alignment(horizontal: .center)

                // Its column takes more of the row, so the words' box widens
                // across it while the words move to its middle.
                Grid {
                    Text("Words that move to the middle")
                        .textAlignment(horizontal: wide ? .center : .start)
                        .background(Palette.raised)
                        .gridColumn(0)
                }
                .columns(.proportional(wide ? 9 : 2), .proportional(1))

                SwitchRow("Longer words", $long)
                SwitchRow("Bold caption", $bold)
                SwitchRow("Wider, words in the middle", $wide)
            }
            .spacing(12)
        }
        """#,
        "HTTPRequestSample": #"""
        // Sources/Samples/Environment/HTTPRequestSample.swift
        @Environment(\.application) private var application
        @State private var said = "Ask for the weather"

        var body: some View {
            VStack {
                // What came back is read here, so an answer builds this closure.
                DebugInfoLabel()

                Button("Weather in Kraków", policy: .cancelPrevious, action: askTheWeather)
                    .accessibilityIdentifier("httpRequest.weather")
                    .alignment(horizontal: .center)

                Text(said)
                    .accessibilityIdentifier("httpRequest.said")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                VStack {
                    Link("Weather by Open-Meteo", address: "https://open-meteo.com/")
                        .accessibilityIdentifier("httpRequest.source")
                        .font(.size(12))
                    Link("CC BY 4.0", address: "https://creativecommons.org/licenses/by/4.0/")
                        .accessibilityIdentifier("httpRequest.license")
                        .font(.size(12))
                }
                .spacing(4)
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func askTheWeather() async throws {
            said = "Asking…"
            do {
                var request = HTTPRequest(
                    "https://api.open-meteo.com/v1/forecast?latitude=50.06&longitude=19.94"
                        + "&current=temperature_2m,wind_speed_10m")
                #if WINUI
                // This endpoint can fail with WinRT's default compression negotiation.
                request.headers["Accept-Encoding"] = "gzip"
                #endif
                let response = try await application.send(request)
                // Any status is an answer: only no answer at all throws.
                guard response.status == 200 else {
                    said = "The server answered \(response.status)"
                    return
                }
                let temperature = Self.number("temperature_2m", in: response.text)
                let wind = Self.number("wind_speed_10m", in: response.text)
                said = "\(temperature) °C, wind \(wind) km/h"
            } catch StateUIError.notPerformed(_, let reason) {
                said = "No answer: \(reason)"
            }
        }

        /// The number after `"name":` in the answer's `current` part - as much of JSON as two numbers need.
        private static func number(_ name: String, in json: String) -> String {
            let current = json.split(separator: "\"current\":").last ?? ""
            guard let found = current.firstRange(of: "\"\(name)\":") else { return "?" }
            return String(current[found.upperBound...].prefix { "-.0123456789".contains($0) })
        }
        """#,
        "HandMovesStateSample": #"""
        // Sources/Samples/Gestures/HandMovesStateSample.swift
        /// WHERE THE PANEL STANDS OR IS GOING: the buttons write it and the hand moves it - one value, traveling under
        /// the law the page declares for it.
        @State private var offset = 0.0

        var body: some View {
            VStack {
                // The hand builds no view: the label says so.
                DebugInfoLabel()

                // The track the panel moves along, the panel at its start.
                ZStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(12)
                        .width(90)
                        .height(80)
                        .alignment(horizontal: .start)
                        // WHAT SHOWS THE STATE: the panel stands where the value is.
                        .translationX($offset)
                        // WHAT GIVES IT TO THE HAND: dragged, the value follows the hand a point a point, less and
                        // less past an end; let go, it is thrown on to the place nearest where the throw would end.
                        .interaction(
                            .value($offset, gesture: .translation(.horizontal))
                                .range(0...180)
                                .snaps([90])
                                .release(.projected(.spring())))
                        .accessibilityIdentifier("panel")
                }
                .width(270)
                .height(80)
                .alignment(horizontal: .center)

                HStack {
                    // THE PROGRAM WRITES THE SAME VALUE: caught on its way, the panel goes on from under the hand.
                    Button("Start") { offset = 0 }

                    Button("Middle") { offset = 90 }

                    Button("End") { offset = 180 }
                }
                .spacing(8)
                .alignment(horizontal: .center)
            }
            .spacing(16)
            // THE LAW THE BUTTONS' WRITES TRAVEL UNDER.
            .motionLaw(.spring(), for: $offset)
        }
        """#,
        "HandOnViewSample": #"""
        // Sources/Samples/Gestures/HandOnViewSample.swift
        @State private var thrown = 0

        var body: some View {
            VStack {
                // The hand builds no view - only a ticket thrown away does, to count it: the label says so.
                DebugInfoLabel()

                // A PRESS GROWS THE CARD A LITTLE, PULLS IT TOWARD ITSELF AND STRETCHES IT THE WAY IT PULLS - on a
                // spring of its own, so nothing jumps as the press goes down or lifts.
                ZStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(16)
                    Text("Press me")
                        .font(.weight(.semibold))
                        .textColor(Palette.onBrand)
                        .alignment(horizontal: .center, vertical: .center)
                }
                .width(220)
                .height(96)
                .alignment(horizontal: .center)
                .interaction(.elasticPress(maximumOffset: 10, scale: 1.03, maximumScale: 1.08))
                .accessibilityIdentifier("pressed")

                // THE HAND TAKES THE CHIP ITSELF: it stays under the hand any way, and goes back where the stack
                // puts it once let go - on the spring its body names.
                ZStack {
                    Rectangle()
                        .fill(Palette.raised)
                        .cornerRadius(22)
                    Text("Drag me")
                        .alignment(horizontal: .center, vertical: .center)
                }
                .width(140)
                .height(44)
                .alignment(horizontal: .center)
                .interaction(.drag(.all))
                .layoutBody(.onChange(response: .milliseconds(320), damping: 0.7))
                .accessibilityIdentifier("dragged")

                // THROWN UP FAR ENOUGH, THE TICKET FLIES ON OUT OF SIGHT, AND `onDismissed` IS TOLD ONCE IT IS OUT.
                // Nothing removes it here, so it comes back where the stack puts it.
                ZStack {
                    Rectangle()
                        .fill(Palette.raised)
                        .cornerRadius(12)
                    Text("Throw me up - \(thrown)")
                        .alignment(horizontal: .center, vertical: .center)
                }
                .width(180)
                .height(56)
                .alignment(horizontal: .center)
                .interaction(.drag(.vertical).dismissal(directions: .up, threshold: 80))
                .onDismissed { _ in thrown += 1 }
                .layoutBody(.onChange(response: .milliseconds(320), damping: 0.8))
                .accessibilityIdentifier("thrown")
            }
            .spacing(28)
        }
        """#,
        "HomeScreenSample": #"""
        // Sources/Samples/CustomLayout/HomeScreenSample.swift
        /// One icon: its name, which is its identity, its glyph and its color.
        struct HomeIcon: Hashable {
            let name: String
            let glyph: ImageSource
            let color: Color
        }

        /// Every icon, board after board: where one stands in the order is where
        /// it stands on the screen.
        static let all: [HomeIcon] = {
            let glyphs: [(String, ImageSource)] = [
                ("Mail", .mail), ("Calendar", .calendar), ("Clock", .clock), ("Photos", .star),
                ("Music", .play), ("Contacts", .person), ("Settings", .settings), ("Health", .heart),
                ("Home", .home), ("Files", .copy), ("Notes", .edit), ("Search", .search),
                ("Share", .share), ("Cloud", .upload), ("Store", .download), ("Links", .link),
                ("Vault", .lock), ("Tips", .info), ("Alerts", .warning), ("Podcasts", .pause),
                ("Sync", .refresh), ("Tasks", .checkmark), ("Menu", .menu), ("More", .more),
                ("Map", .forward), ("News", .add), ("Books", .back), ("Weather", .up),
                ("Trash", .delete), ("Inbox", .down), ("Focus", .close), ("Budget", .remove),
                ("Friends", .person), ("Journal", .edit), ("Timer", .clock), ("Favorites", .star),
                ("Fitness", .heart), ("Videos", .play), ("Wallet", .lock), ("Backup", .upload),
                ("Reader", .info), ("Garden", .home), ("Chat", .mail), ("Agenda", .calendar),
                ("Remote", .settings), ("Shortcuts", .link), ("Albums", .copy), ("Compass", .forward),
            ]
            let colors: [Color] = [
                Color(hex: 0x7C3AED), Color(hex: 0x2563EB), Color(hex: 0x0D9488), Color(hex: 0xD97706),
                Color(hex: 0xDB2777), Color(hex: 0x4F46E5), Color(hex: 0x16A34A), Color(hex: 0xDC2626),
            ]
            return glyphs.enumerated().map { index, glyph in
                HomeIcon(name: glyph.0, glyph: glyph.1, color: colors[index % colors.count])
            }
        }()

        /// How many icons stand across a board and down it: as many as fit the
        /// room at an icon's own size - 84 by 96 - six at most each way.
        struct Fit: Equatable {
            var columns = 4
            var rows = 5

            var perBoard: Int { columns * rows }

            /// The fit of `room`.
            static func of(_ room: Rect) -> Fit {
                guard room.width > 0, room.height > 0 else { return Fit() }
                return Fit(columns: min(max(Int((room.width - 16) / 84), 1), 6),
                           rows: min(max(Int((room.height - 16) / 96), 1), 6))
            }

            /// The board of this grid that shows most of the icons `page` of
            /// `before` showed - the first of two that show as many - of `count`:
            /// a turned phone keeps its place among the icons.
            func board(showing page: Int, of before: Fit, count: Int) -> Int {
                let shown = page * before.perBoard ..< min((page + 1) * before.perBoard, count)
                var best = (board: 0, icons: 0)
                for board in 0..<max((count + perBoard - 1) / perBoard, 1) {
                    let here = board * perBoard ..< min((board + 1) * perBoard, count)
                    let icons = shown.clamped(to: here).count
                    if icons > best.icons { best = (board, icons) }
                }
                return best.board
            }
        }

        /// How the boards turn - and the dots with them: one state, one motion.
        static let turning = MotionLaw.spring(response: .milliseconds(380), damping: 0.86)

        /// How an icon grows into its app, and how the app closes onto the icon.
        static let opening = MotionLaw.spring(response: .milliseconds(320), damping: 0.88)
        static let closing = MotionLaw.spring(response: .milliseconds(280), damping: 0.9)

        /// How the words on an app come in: slowly, then all at once; and how the
        /// app follows the hand pulling it - a short spring a step behind, still
        /// moving at the hand's speed as the hand lets go, so the close goes on
        /// from there.
        static let late = MotionLaw.eased(.milliseconds(300), curve: .cubicIn)
        static let following = MotionLaw.spring(response: .milliseconds(80), damping: 1)

        /// The icons, in order.
        @State private var icons = Self.all

        /// Which board is in front - handed on with `$`, never read in the body.
        @State private var board = 0.0

        /// The grid the boards' room fits, which the body reads: a new grid is a
        /// new description, and every icon travels to its new place.
        @State private var fit = Fit()

        /// The icon whose app is open, by its name.
        @State private var opened: String?

        var body: some View {
            let (count, fit) = (icons.count, self.fit)
            let boards = max((count + fit.perBoard - 1) / fit.perBoard, 1)

            return Grid {
                Grid {
                    // THE BOARDS: a unit of the parameters is the room's width, so a
                    // board is the room however wide it grows. Each board is a
                    // keyframe: the icons are placed once a board, and between
                    // two they go straight - as the arithmetic says they do.
                    Layout(icons, id: \.name, parameters: $board) { icon in
                        // A VIEW OF ITS OWN: a new order builds no icon again,
                        // only the one opened or closed.
                        HomeTile(icon: icon, open: opened == icon.name, opened: $opened)
                    } placements: { context, board in
                        (0..<count).map { Self.place($0, board, context.bounds, fit) }
                    }
                    // A BOARD A KEYFRAME: the arithmetic is asked at whole boards,
                    // and the icons are blended between them.
                    .axis(range: 0...Double(boards - 1), keyframes: .every(1))
                    // A PAGE A HAND: the room's width turns one board, the next
                    // at most, however far or fast the hand goes.
                    .interaction(
                        .value($board, gesture: .swipe(.horizontal, unit: .containerLength))
                            .reversed(true)
                            .range(0...Double(boards - 1))
                            .snaps(.every(1))
                            .release(.projected(.eased(.milliseconds(400)))))
                    // HELD, AN ICON LEAVES ITS BOARD for the hand - each icon
                    // says so itself, below: each move gives it the slot under
                    // the hand, and the others travel to make room; held still at
                    // an edge, the boards turn under it.
                    .onItemDragUpdated { drag in
                        guard drag.phase == .changed else { return }
                        // The icon under the hand gives the held one its place.
                        if let over = drag.over, let place = icons.firstIndex(where: { $0.name == over }) { move(drag.id, to: place) }
                        // At an edge, standing there or pushed against it fast, the board turns.
                        if drag.still >= .milliseconds(500) || Self.pushes(drag) {
                            try turn(at: drag.at, in: drag.bounds, of: boards)
                        }
                    }
                }
                .gridRow(0)
                .clipsContent(true)
                // THE GRID THE ROOM FITS: a turned phone or a window grown or
                // shrunk moves icons to other boards, or makes them larger. The
                // room is heard as it is laid out, and no body reads it.
                .samples(\.layoutFrame) { fitted(to: $0) }

                // THE DOTS wear the same parameters - one state, so one motion: they go
                // with the hand and with every throw, no body read of it.
                Layout(Array(0..<boards), parameters: $board) { _ in
                    Rectangle()
                        .fill(Palette.text)
                        .cornerRadius(4)
                } placements: { context, board in
                    (0..<boards).map { dot($0, of: boards, board, context.bounds) }
                }
                .height(16)
                .gridRow(1)

                // AN ICON OPENED: its app over the boards and their dots, grown out
                // of the icon - and closed, by `opened = nil`, back onto it.
                if let icon = icons.first(where: { $0.name == opened }) {
                    HomeApp(icon: icon, opened: $opened)
                        .gridRow(0)
                        .gridRowSpan(2)
                }
            }
            .rows(.fill, .automatic)
            .rowSpacing(8)
            // THE LAW `board` TRAVELS UNDER, wherever it is shown.
            .motionLaw(Self.turning, for: $board)
        }

        /// The grid `room` fits, written where it changed - the board in front
        /// the one that shows most of what it showed, at once, as the icons
        /// travel to their new places.
        private func fitted(to room: Rect) {
            let now = Fit.of(room)
            guard now != fit else { return }
            let showing = now.board(showing: Int(board.rounded()), of: fit, count: icons.count)
            fit = now
            guard Double(showing) != board else { return }

            // Put there at once where the boards are shown - no travel between
            // two grids - and a plain write where nothing shows them yet.
            if let channel = $board.motionChannel {
                _ = try? channel.move(to: Double(showing), .none)
            } else {
                board = Double(showing)
            }
        }

        /// The icon `name` taken out of its place and put at `slot`: a new order, which
        /// the others travel to.
        private func move(_ name: String, to slot: Int) {
            guard let from = icons.firstIndex(where: { $0.name == name }), from != slot else { return }
            icons.insert(icons.remove(at: from), at: slot)
        }

        /// Whether the hand reached the edge it stands at going that way faster
        /// than 600 points a second.
        private static func pushes(_ drag: ItemDragUpdate<String>) -> Bool {
            drag.at.x > drag.bounds.width - 24 && drag.velocity.x > 600 || drag.at.x < 24 && drag.velocity.x < -600
        }

        /// The board on the side of the room `point` stands at the edge of, if
        /// there is one that way.
        private func turn(at point: Point, in room: Rect, of boards: Int) throws {
            let page = Int(board.rounded())
            if point.x > room.width - 24, page < boards - 1 { try $board.motionChannel?.move(to: Double(page + 1)) }
            if point.x < 24, page > 0 { try $board.motionChannel?.move(to: Double(page - 1)) }
        }

        /// Where the icon at `slot` stands: on its board, in its row and column
        /// of `fit`, the boards side by side a room's width apart - larger where
        /// the room gives a cell more than an icon's own size.
        static func place(_ slot: Int, _ board: Double, _ room: Rect, _ fit: Fit) -> Placement {
            // The icon at its own size in the middle of its cell, made larger
            // about its middle as far as the cell lets it: drawn, it covers its
            // own cell and no other, so a press takes the icon under it.
            Placement(cell(slot, board, room, fit), transform: .scale(enlarged(room, fit)))
        }

        /// The icon at `slot` at its own size, in the middle of its cell.
        static func cell(_ slot: Int, _ board: Double, _ room: Rect, _ fit: Fit) -> Rect {
            let (page, cell) = slot.quotientAndRemainder(dividingBy: fit.perBoard)
            let width = (room.width - 16) / Double(fit.columns)
            let height = (room.height - 16) / Double(fit.rows)
            let x = (Double(page) - board) * room.width + 8 + Double(cell % fit.columns) * width
            let y = 8 + Double(cell / fit.columns) * height
            return Rect(x: x + (width - 84) / 2, y: y + (height - 96) / 2, width: 84, height: 96)
        }

        /// How much larger than its own size an icon is drawn in `fit`'s cells.
        static func enlarged(_ room: Rect, _ fit: Fit) -> Double {
            min((room.width - 16) / Double(fit.columns) / 84, (room.height - 16) / Double(fit.rows) / 96)
        }

        /// Where the dot of `page` stands under the boards: lit as its board comes
        /// in front.
        private func dot(_ page: Int, of pages: Int, _ board: Double, _ room: Rect) -> Placement {
            let x = room.width / 2 + (Double(page) - Double(pages - 1) / 2) * 16

            return Placement(
                Rect(x: x - 4, y: room.height / 2 - 4, width: 8, height: 8),
                opacity: 0.25 + 0.75 * max(1 - abs(board - Double(page)), 0))
        }

        /// How what is on an app's surface comes in: faded in as the app appears.
        static let landing = Transition(enter: .opacity, exit: .identity).initialAppearance(true)

        /// An icon's app, over the boards: it grows out of the icon's square and
        /// closes back onto it, its words on it - they come in as it lands; pulled
        /// up by the bar at its foot, or pressed there, it closes.
        struct HomeApp: View {
            let icon: HomeIcon
            @Binding var opened: String?

            /// Where the hand draws the app: moved, and scaled about its foot -
            /// the same each way. An app opened again stands whole.
            @State private var x = 0.0
            @State private var y = 0.0
            @State private var size = 1.0

            var body: some View {
                ZStack {
                    // THE APP, of one id with the icon's square - the icon's name:
                    // the two are drawn as one on the way, its words with it, its
                    // corner going from the square's to its own as far as it has
                    // got.
                    ZStack {
                        // THE WORDS come in slowly, then all at once: unseen while
                        // the app is still small.
                        VStack {
                            ZStack {
                                Rectangle()
                                    .fill(.white)
                                    .cornerRadius(48)
                                    .opacity(0.3)
                                Image(icon.glyph)
                                    .width(48)
                                    .height(48)
                                    .alignment(horizontal: .center, vertical: .center)
                            }
                            .width(96)
                            .height(96)
                            .alignment(horizontal: .center)

                            Text(icon.name)
                                .font(.size(24).weight(.semibold))
                                .textColor(.white)
                                .alignment(horizontal: .center)
                        }
                        .spacing(12)
                        .alignment(vertical: .center)
                        .transition(HomeScreenSample.landing)
                        .motionLaw(HomeScreenSample.late)

                        // THE BAR AT ITS FOOT, coming in with the words: held, it
                        // takes the app up with the hand; pressed, it closes the app.
                        ZStack {
                            Rectangle()
                                .fill(.white)
                                .cornerRadius(3)
                                .opacity(0.7)
                                .width(120)
                                .height(6)
                                .alignment(horizontal: .center, vertical: .center)
                        }
                        .height(40)
                        .alignment(vertical: .bottom)
                        .transition(HomeScreenSample.landing)
                        .motionLaw(HomeScreenSample.late)
                        .onPanUpdated { pan in try pulled(pan) }
                        .onTapped { opened = nil }
                        .accessibilityIdentifier("home.app.bar")
                    }
                    .background(icon.color)
                    .shape(.roundedRectangle(24))
                    .transitionID(icon.name)
                    .motionLaw(HomeScreenSample.opening)
                }
                // THE APP AS THE HAND DRAWS IT: moved, and scaled about its foot,
                // where the hand holds it. Closed, it goes on from there onto its
                // icon at the speed it had.
                .translationX($x)
                .translationY($y)
                .scaleX($size)
                .scaleY($size)
                .pivotY(1)
                .accessibilityIdentifier("home.app")
                // Let go short, the app stands again under the opening law.
                .motionLaw(HomeScreenSample.opening, for: $x)
                .motionLaw(HomeScreenSample.opening, for: $y)
                .motionLaw(HomeScreenSample.opening, for: $size)
            }

            /// The hand on the app's bar: the app follows it, smaller the farther
            /// up; let go high enough, or thrown up, it closes; let go lower, it
            /// goes back.
            private func pulled(_ pan: PanUpdate) throws {
                switch pan.phase {
                case .began:
                    break
                case .changed:
                    let lift = min(pan.total.y, 0)
                    try $x.motionChannel?.move(to: pan.total.x, HomeScreenSample.following)
                    try $y.motionChannel?.move(to: lift, HomeScreenSample.following)
                    try $size.motionChannel?.move(to: max(0.4, 1 + lift / 450), HomeScreenSample.following)
                case .ended where pan.total.y < -120 || pan.velocity.y < -800:
                    opened = nil
                default:
                    (x, y, size) = (0, 0, 1)
                }
            }
        }

        /// One icon: its glyph on a light disc on a rounded square of its color -
        /// the glyph in the platform's own color, which shows on the disc in a
        /// light theme and a dark one alike - and its name under it; larger while
        /// the hand holds it; pressed, its app opens out of it.
        struct HomeTile: View {
            let icon: HomeIcon
            let open: Bool
            @Binding var opened: String?

            var body: some View {
                VStack {
                    if open {
                        // WHILE ITS APP IS OPEN, THE SQUARE IS THE APP'S: its
                        // place here stands empty.
                        Spacer()
                            .width(60)
                            .height(60)
                            .alignment(horizontal: .center)
                    } else {
                        ZStack {
                            Rectangle()
                                .fill(.white)
                                .cornerRadius(21)
                                .opacity(0.3)
                                .width(42)
                                .height(42)
                                .alignment(horizontal: .center, vertical: .center)

                            Image(icon.glyph)
                                .width(26)
                                .height(26)
                                .alignment(horizontal: .center, vertical: .center)
                        }
                        .background(icon.color)
                        .shape(.roundedRectangle(14))
                        .width(60)
                        .height(60)
                        .alignment(horizontal: .center)
                        // ONE TRANSITION ID WITH ITS APP, the icon's name: the app
                        // grows out of the square and closes onto it, the two
                        // crossing over near the square.
                        .transitionID(icon.name)
                        .motionLaw(HomeScreenSample.closing)
                    }

                    Text(icon.name)
                        .font(.size(12))
                        .alignment(horizontal: .center)
                }
                .spacing(6)
                .alignment(vertical: .center)
                // LIFTED WHILE THE HAND HOLDS IT, so the hand knows it has it - the
                // icon's own state, on a spring that goes a little past and back.
                .controlState(.dragging) { $0.scale(1.18) }
                .motionLaw(.spring(response: .milliseconds(260), damping: 0.55), .transform)
                // THE HAND TAKES THE ICON ITSELF once a press has stood still on
                // it: said here, in the icon's own body, so a new order still
                // builds no icon again.
                .interaction(.drag(.all, begins: .longPress))
                // A PRESS THE HAND DID NOT TAKE OPENS THE ICON'S APP.
                .onTapped { opened = icon.name }
                .accessibilityIdentifier("home.icon.\(icon.name)")
            }
        }

        """#,
        "HostTimeSample": #"""
        // Sources/Samples/DateTime/HostTimeSample.swift
        @Environment(\.application) private var application
        @Environment(\.locale) private var locale
        @State private var today = ""
        @State private var clocks: [(String, String)] = []
        @State private var season = ""

        /// A few zones a user will recognize, including one at half past the
        /// hour - Kolkata is +05:30, and an offset that crosses as whole minutes
        /// is what makes that ordinary rather than a special case.
        static let cities = [
            "UTC", "America/New_York", "Europe/Warsaw", "Asia/Kolkata", "Asia/Tokyo",
        ]

        var body: some View {
            VStack {
                // What the host answered is read here, so each ask builds this
                // closure again.
                DebugInfoLabel()

                Text("Here: \(locale.timeZone?.identifier ?? "…") \(today)")
                    .font(.size(17).weight(.bold))

                Text(season)
                    .font(.size(13))
                    .textColor(Palette.subtle)

                ForEach(clocks, id: \.0) { clock in
                    HStack {
                        Text(clock.0)
                            .font(.size(14))
                            .alignment(horizontal: .start)

                        Text(clock.1)
                            .font(.size(14))
                            .textColor(Palette.accent)
                            .alignment(horizontal: .end)
                            .textAlignment(horizontal: .end)
                    }
                    .spacing(12)
                }

                Button("Read again", policy: .ignoreWhileRunning) { try await read() }
                    .alignment(horizontal: .center)
            }
            .spacing(10)
            .onCreated { try await read() }
        }

        /// One reading: the host's clock, and each city seen from the user's zone.
        private func read() async throws {
            let clock = application.clock
            today = try await clock.today().text

            let now = try await clock.now()
            let here = try await clock.utcOffset()
            let winter = try await clock.utcOffset(
                on: LocalDate(year: 2026, month: 1, day: 15))

            // A day long before the zones: Warsaw's own mean time, as the zone
            // database keeps it for any year - the year 50 is the year 50.
            let ancient = try await clock.utcOffset(
                of: "Europe/Warsaw", on: LocalDate(year: 50, month: 7, day: 1))

            season = "Offset now \(offsetText(here)), on 15 January \(offsetText(winter)), "
                + "in Warsaw on 1 July 50 \(offsetText(ancient))"

            var found: [(String, String)] = []
            for city in Self.cities {
                let there = try await clock.utcOffset(of: TimeZoneName(city))
                found.append((city, "\(shifted(now, by: there - here).text)  \(offsetText(there))"))
            }

            clocks = found
        }

        /// The same time of day, seen from another zone: seconds since midnight plus
        /// the difference between the two offsets, wrapped into the day.
        private func shifted(_ time: LocalTime, by difference: Duration) -> LocalTime {
            let midnight = time.hour * 3600 + time.minute * 60 + time.second
            let moved = midnight + Int(difference.components.seconds)
            let day = (moved % 86400 + 86400) % 86400

            return LocalTime(hour: day / 3600, minute: (day % 3600) / 60, second: day % 60)
        }

        /// `UTC+05:30`, written by hand - a formatter is Foundation, and this sample is
        /// about not needing one.
        private func offsetText(_ offset: Duration) -> String {
            let minutes = Int(offset.components.seconds) / 60
            let sign = minutes < 0 ? "-" : "+"
            let hh = abs(minutes) / 60
            let mm = abs(minutes) % 60

            return "UTC\(sign)\(hh < 10 ? "0" : "")\(hh):\(mm < 10 ? "0" : "")\(mm)"
        }
        """#,
        "IconButtonSample": #"""
        // Sources/Samples/BasicInput/IconButtonSample.swift
        @State private var taps = 0
        @State private var pressed = false
        @State private var side = IconSide.start
        @State private var gap = 8.0
        @State private var wide = false
        @State private var shown = TextAndIconShown.textAndIcon
        @State private var toolSize = 14.0

        static let sides: [IconSide] = [.start, .top, .end, .bottom]
        static let showings: [TextAndIconShown] = [.textAndIcon, .textOnly, .iconOnly]

        var body: some View {
            VStack {
                // The count is read here, so a press builds this closure again.
                DebugInfoLabel()

                HStack {
                    // Its words name it to a screen reader; the picture stands alone.
                    Button {
                        taps += 1
                    } label: {
                        Label("Media", icon: "nav_media.png")
                    }
                    .shows(.iconOnly)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(64)
                    .height(64)
                    .padding(12)
                    .stroke(Palette.outline)
                    .lineWidth(1)
                    .shape(.roundedRectangle(12))
                    .onPressed { pressed = true }
                    .onReleased { pressed = false }

                    Button {
                        taps += 1
                    } label: {
                        Label("Layout", icon: "nav_layout.png")
                    }
                    .shows(.iconOnly)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(64)
                    .height(64)
                    .padding(12)
                    .background(Palette.accentWash)
                    .shape(.roundedRectangle(32))
                }
                .spacing(12)
                .alignment(horizontal: .center)

                Text(pressed ? "Held down" : "Tapped \(taps) time\(taps == 1 ? "" : "s")")
                    .font(.size(14))
                    .alignment(horizontal: .center)

                // Words and a picture: the picture on the side chosen, the gap
                // between them as the slider says - together, however wide; a
                // capsule however tall its picture makes it.
                Button {
                    taps += 1
                } label: {
                    Label("Media", icon: .play).iconSize(34).iconSide(side).iconSpacing(gap)
                }
                .shape(.capsule)
                .shows($shown)
                .alignment(horizontal: wide ? .fill : .center)

                Picker(Self.sides, selection: $side) { "\($0)".titled }
                    .placeholder("Picture")
                    .alignment(horizontal: .center)

                Slider($gap)
                    .minimum(0)
                    .maximum(24)

                Picker(Self.showings, selection: $shown) { "\($0)".titled }
                    .placeholder("Shows")
                    .alignment(horizontal: .center)

                SwitchRow("Full width", $wide)

                // Tools of the platform's glyphs, each in the square the slider says, on every platform alike.
                HStack {
                    Button {
                        taps += 1
                    } label: {
                        Label("Save", icon: .download).iconSize(toolSize)
                    }
                    .shows(.iconOnly)
                    Button {
                        taps += 1
                    } label: {
                        Label("Add", icon: .add).iconSize(toolSize)
                    }
                    .shows(.iconOnly)
                    Button {
                        taps += 1
                    } label: {
                        Label("Info", icon: .info).iconSize(toolSize)
                    }
                    .shows(.iconOnly)
                }
                .spacing(8)
                .alignment(horizontal: .center)

                Slider($toolSize)
                    .minimum(10)
                    .maximum(32)
            }
            .spacing(12)
        }
        """#,
        "IconSample": #"""
        // Sources/Samples/Media/IconSample.swift
        /// The hue of the picture the application makes.
        @State private var hue = 0.6

        var body: some View {
            VStack {
                Grid {
                    ForEach(Array(ImageSource.platformIcons.enumerated()), id: \.offset) { place, icon in
                        VStack {
                            Image(icon)
                                .width(24)
                                .height(24)
                                .alignment(horizontal: .center)

                            Text("\(icon)")
                                .font(.caption)
                                .textAlignment(horizontal: .center)
                        }
                        .spacing(4)
                        .gridColumn(place % 4)
                        .gridRow(place / 4)
                    }
                }
                .columns(.fill(count: 4))
                .rows(.automatic(count: 8))
                .rowSpacing(12)

                SectionTitle("In a tint of their own")

                HStack {
                    Image(.star).tint(.orange).width(24).height(24)
                    Image(.heart).tint(.red).width(24).height(24)
                    Image(.checkmark).tint(.green).width(24).height(24)
                }
                .spacing(12)

                SectionTitle("In the button's color")

                HStack {
                    Button {} label: {
                        Label("Share", icon: .share)
                    }

                    Button {} label: {
                        Label("Delete", icon: .delete)
                    }
                    .role(.destructive)

                    Button {} label: {
                        Label("Settings", icon: .settings)
                    }
                    .shows(.iconOnly)
                }
                .spacing(12)
                .wraps(true)

                SectionTitle("Made as bytes")

                HStack {
                    // Four pixels a point, shown as large as the icons above.
                    Image(.bytes(MadePicture.rings(side: 96, hue: hue)))
                        .width(24)
                        .height(24)
                        .alignment(vertical: .center)

                    Button("Make another") { hue = (hue + 0.17).truncatingRemainder(dividingBy: 1) }
                        .alignment(vertical: .center)
                }
                .spacing(12)
            }
            .spacing(12)
        }
        """#,
        "IdentitySample": #"""
        // Sources/Samples/Fundamentals/IdentitySample.swift
        @State private var items = ["Alpha", "Beta", "Gamma"]
        @State private var nextItem = 1

        var body: some View {
            VStack {
                HStack {
                    Button("Add") {
                        items.append("Item \(nextItem)")
                        nextItem += 1
                    }

                    Button("Insert at the top") {
                        items.insert("Item \(nextItem)", at: 0)
                        nextItem += 1
                    }

                    Button("Rotate") { items = Array(items.dropFirst()) + [items[0]] }
                        .isEnabled(items.count > 1)
                }
                .spacing(10)
                .wraps(true)

                // Each row is identified by its ITEM - ForEach's rule, and the
                // reason a plain `for` does not compile here: known by position,
                // an inserted row would rewrite every row into the one below it.
                // A row may still write `.id()` of its own, and the author's wins.
                VStack {
                    // The list is described again on every change, and the rows
                    // keep their controls through it - which is what identity is.
                    DebugInfoLabel()

                    ForEach(items) { item in
                        IdentityRow(item: item, items: $items)                    
                    }
                }
                .spacing(6)
            }
            .spacing(12)
        }

        /// One row, with something worth keeping in it: what is typed lives in the
        /// row's own state, and its native field keeps the focus and the caret - all
        /// of it staying with the row as rows come and go around it.
        private struct IdentityRow: View {
            let item: String
            @Binding var items: [String]
            @State private var typed = ""

            var body: some View {
                // The field takes what the name and the button leave.
                Grid {
                    Text(item)
                        .font(.size(15))
                        .alignment(vertical: .center)

                    TextField($typed)
                        .accessibilityIdentifier("identity.typed")
                        .accessibilityLabel("Anything typed here")
                        .placeholder("type here")
                        .gridColumn(1)

                    Button("Remove") { items = items.filter { $0 != item } }
                        .gridColumn(2)
                }
                .columns(.fixed(90), .fill, .automatic)
                .columnSpacing(10)
            }
        }
        """#,
        "ImageSample": #"""
        // Sources/Samples/Media/ImageSample.swift
        /// Whether the picture with frames runs them.
        @State private var animates = true
        @Environment(\.device) private var device

        var body: some View {
            VStack {
                HStack {
                    Image("nav_home.png")
                        .width(48)
                        .height(48)

                    Image("nav_layout.png")
                        .width(48)
                        .height(48)

                    Image("nav_input.png")
                        .width(48)
                        .height(48)

                    Image("nav_shell.png")
                        .width(48)
                        .height(48)
                }
                .spacing(16)
                .alignment(horizontal: .center)

                SectionTitle("Fit, fill or stretch")

                // The same square picture in the same wide box, so the only
                // difference between the three is the content mode.
                HStack {
                    VStack {
                        Image("nav_media.png")
                            .contentMode(.fit)
                            .width(96)
                            .height(60)
                            .background(Palette.well)

                        Text(".contentMode(.fit)")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(4)

                    VStack {
                        Image("nav_media.png")
                            .contentMode(.fill)
                            .width(96)
                            .height(60)
                            .background(Palette.well)

                        Text(".contentMode(.fill)")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(4)

                    VStack {
                        Image("nav_media.png")
                            .contentMode(.stretch)
                            .width(96)
                            .height(60)
                            .background(Palette.well)

                        Text(".contentMode(.stretch)")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(4)
                }
                .wraps(true)
                .spacing(16)
                .alignment(horizontal: .center)

                SectionTitle("One per theme")

                // An Image has no tint, so what changes with the theme is the FILE:
                // `nav_gestures_dark.png` stands beside `nav_gestures.png` in the
                // application's pictures, and is drawn in its place while the theme
                // is dark. `warning.png` has no such file and is drawn as it is.
                HStack {
                    Image("nav_gestures.png")
                        .width(32)
                        .height(32)

                    Text("a dark file beside it - switch the system between light and dark")
                        .font(.size(13))
                        .alignment(vertical: .center)
                }
                .spacing(12)

                HStack {
                    Image("warning.png")
                        .width(32)
                        .height(32)

                    Text("one file, the same in both themes")
                        .font(.size(13))
                        .alignment(vertical: .center)
                }
                .spacing(12)

                SectionTitle("A picture with frames")

                // A GIF runs its frames while `isAnimating` says so, and stands on
                // the one it reached while it does not.
                HStack {
                    Image("dots_turning.gif")
                        .isAnimating($animates)
                        .width(48)
                        .height(48)
                        .accessibilityIdentifier("image.turning")

                    // The switch stands where the platform starts and stops a
                    // picture's frames: elsewhere it would promise what is not.
                    if device.honors(ImageContract.isAnimating) {
                        Toggle("Animating", isOn: $animates).kind(.switch)
                            .accessibilityIdentifier("image.animates")
                            .alignment(vertical: .center)
                    }
                }
                .spacing(12)
            }
            .spacing(12)
        }
        """#,
        "InteropActsSample": #"""
        // Sources/Samples/Interop/InteropActsSample.swift
        @Environment(\.application) private var application
        @State private var line = "Hello from StateUI"
        @State private var status = "nothing asked yet"
        @State private var tenStars = false
        @State private var stars = Control<RatingBar>()

        var body: some View {
            VStack {
                DebugInfoLabel()

                TextField($line)
                    .accessibilityIdentifier("interopActs.line")
                    .accessibilityLabel("A line for the log")

                Button("Write it to the system's log", policy: .ignoreWhileRunning) {
                    try await application.call(GalleryContract.log, line)
                    status = "logged"
                }

                Button("Ask about the battery", policy: .ignoreWhileRunning) {
                    let (level, charging) = try await application.call(GalleryContract.batteryLevel)

                    // A desktop without a battery answers 0, so only a level
                    // above zero counts.
                    status = level <= 0
                        ? "this device does not say"
                        : "battery \(Int((level * 100).rounded()))%" + (charging ? ", charging" : "")
                }

                Button("Call something nobody registered", policy: .ignoreWhileRunning) {
                    do {
                        try await application.call(GalleryContract.nobody)
                        status = "that should have thrown"
                    } catch {
                        status = "thrown: \(error)"
                    }
                }

                RatingBar()
                    .maximum(tenStars ? 10 : 5)
                    .rating(4)
                    .alignment(horizontal: .center)
                    .control(stars)

                SwitchRow("Ten stars", $tenStars)

                Button("Flash the bar", policy: .ignoreWhileRunning) {
                    try await stars.flash()
                    status = "flashed"
                }

                Text(status)
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
            }
            .spacing(8)
        }
        """#,
        "InteropControlSample": #"""
        // Sources/Samples/Interop/InteropControlSample.swift
        @State private var signal = TrafficSignal.stop

        var body: some View {
            VStack {
                DebugInfoLabel()

                // The light reads the state itself; a lamp tapped lands on it.
                TrafficLight()
                    .signal($signal)
                    .alignment(horizontal: .center)

                Text("signal: \(signal)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Button("Advance") {
                    let all = TrafficSignal.allCases
                    signal = all[(all.firstIndex(of: signal)! + 1) % all.count]
                }
            }
            .spacing(8)
        }
        """#,
        "InteropEventsSample": #"""
        // Sources/Samples/Interop/InteropEventsSample.swift
        @State private var battery = "not heard yet"
        @State private var log: [String] = []

        var body: some View {
            VStack {
                DebugInfoLabel()

                Text("battery: \(battery)")
                    .font(.size(17))

                Text(log.isEmpty
                    ? "Plug or unplug the power."
                    : log.suffix(4).joined(separator: "\n"))
                    .font(.size(13))
                    .textColor(Palette.subtle)
            }
            .spacing(8)
            // Heard while the page stands: subscribed as it is made, cancelled as it leaves.
            .onHostEvent(GalleryContract.batteryChanged) { level, charging in
                battery = "\(Int((level * 100).rounded()))%" + (charging ? ", charging" : "")
                log.append("\(log.count + 1). battery: \(battery)")
            }
        }
        """#,
        "KeyPressSample": #"""
        // Sources/Samples/BasicInput/KeyPressSample.swift
        @State private var query = ""
        @State private var row = 0

        var body: some View {
            VStack {
                Text("Type in the field: the arrows move through the list, and Escape empties the field.")
                    .font(.size(14))

                VStack {
                    TextField($query)
                        .placeholder("Search")
                        // A word suggestion standing in the field would take the arrows and Escape first.
                        .isTextPredictionEnabled(false)
                        // The field takes these keys while it holds the keyboard. Page Up and Page Down go to the
                        // ends; Tab goes down a row, and back up with Shift held.
                        .onKeyPressed([.upArrow, .downArrow, .pageUp, .pageDown, .tab, .escape]) { press in
                            switch press.key {
                            case .escape: query = ""
                            case .pageUp: row = 0
                            case .pageDown: row = 2
                            case .tab: row = min(2, max(0, row + (press.modifiers.contains(.shift) ? -1 : 1)))
                            default: row = min(2, max(0, row + (press.key == .upArrow ? -1 : 1)))
                            }
                        }
                        .accessibilityIdentifier("keyPress.search")

                    Text(row == 0 ? "▸ Apples" : "Apples")
                    Text(row == 1 ? "▸ Bread" : "Bread")
                    Text(row == 2 ? "▸ Cheese" : "Cheese")
                }
                .spacing(6)
            }
            .spacing(16)
        }
        """#,
        "KeyboardSample": #"""
        // Sources/Samples/Text/KeyboardSample.swift
        @Environment(\.window) private var window
        @State private var name = ""
        @State private var note = ""
        @State private var said = ""
        @State private var editing = false

        @State private var first = Control<TextField>()

        var body: some View {
            VStack {
                // `said` is read here, so the answer below builds this closure.
                DebugInfoLabel()

                VStack {
                    TextField($name)
                        .accessibilityIdentifier("keyboard.name")
                        .accessibilityLabel("Name")
                        .placeholder("Name")
                        .control(first)

                    TextField($note)
                        .accessibilityIdentifier("keyboard.note")
                        .accessibilityLabel("Note")
                        .placeholder("Note")
                }
                .spacing(8)
                .padding(4)
                .stroke(editing ? Palette.accent : Palette.outline)
                .lineWidth(1)
                .onFocusWithinChanged { editing = $0 }

                HStack {
                    Button("Focus first", policy: .ignoreWhileRunning) { try await first.focus() }
                        .alignment(horizontal: .fill)

                    Button("Unfocus first", policy: .ignoreWhileRunning) { try await first.unfocus() }
                        .alignment(horizontal: .fill)
                }
                .spacing(8)
                .wraps(true)

                Button("Close keyboard", policy: .ignoreWhileRunning) {
                    said = try await window.hideOnScreenKeyboard()
                        ? "Focus released"
                        : "Nothing was focused"
                }

                let keyboard = window.isOnScreenKeyboardVisible ? "Keyboard visible" : "Keyboard hidden"
                Text(said.isEmpty ? keyboard : "\(keyboard) · \(said)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
            }
            .spacing(12)
        }
        """#,
        "LabelSides": #"""
        // Sources/Samples/Text/LabelSample.swift
        @State private var side = IconSide.automatic
        @State private var pictured = true

        var body: some View {
            VStack {
                HStack {
                    Label("Start", icon: .star).iconSide(.start)
                    Label("End", icon: .star).iconSide(.end)
                    Label("Top", icon: .star).iconSide(.top)
                    Label("Bottom", icon: .star).iconSide(.bottom)
                }
                .spacing(24)

                // The side from a state: the picture and the words change
                // places, and neither is made again. With no picture the words
                // stand alone, no room kept for one.
                Label("Photos", icon: pictured ? "nav_media.png" : nil)
                    .iconSide($side)
                    .iconSize(32)
                    .font(.size(17))
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("label.sided")

                Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                    .accessibilityLabel("Picture's side")
                    .accessibilityIdentifier("label.side")

                SwitchRow("With its picture", $pictured)
            }
            .spacing(20)
        }
        """#,
        "LabelStates": #"""
        // Sources/Samples/Text/LabelSample.swift
        /// What the status line says, and whether the rows' pictures stand larger.
        @State private var status = "Synced"
        @State private var large = false

        var body: some View {
            VStack {
                Label("Home", icon: .home)
                Label("Favorites", icon: .star).textColor(.orange).font(.weight(.semibold))

                // Words from a state: the label shows each new text, and nothing is built again.
                HStack {
                    Label($status, icon: .refresh)
                    Button("Sync") { status = status == "Synced" ? "Syncing…" : "Synced" }
                }
                .spacing(12)

                // A sidebar's rows: every picture in one square, as far from its words.
                VStack {
                    Label("Inbox", icon: .mail).iconSize(large ? 28 : 20).iconSpacing(12)
                    Label("Calendar", icon: .calendar).iconSize(large ? 28 : 20).iconSpacing(12)
                    Label("Gallery", icon: "nav_home.png")
                        .iconSize(large ? 28 : 20).iconSpacing(12)
                }
                .spacing(10)

                Toggle("Larger pictures", isOn: $large).kind(.switch)
            }
            .spacing(12)
            // On the page's bar: words nobody chooses, in their color where the bar draws one.
            .toolbar { Label("Favorites", icon: .star).textColor(.orange) }
        }
        """#,
        "LayerCost": #"""
        // Sources/Samples/Fundamentals/TwoLayersSample.swift
        /// The value the two blocks show, one reading it and one handed it.
        @State private var counter = 0

        /// How many views stand in each block - the thing a rebuild describes.
        @State private var leaves = 100

        var body: some View {
            // The same two layers inside a subtree worth describing: `leaves`
            // little views, plus the counter. Each side times its OWN describe -
            // the clock is read at the top of the closure and again by a view
            // standing after the leaves - so the number is what describing it cost.
            VStack {
                // In layer one the get is in the block's own closure, so a press
                // describes every leaf in it again, and its reading says how long
                // that took.
                HStack {
                    Button("+1") { counter += 1 }
                        .accessibilityIdentifier("cost.add")

                    // A choice of more than two, so a button that cycles them.
                    Button("Views: \(leaves)") { leaves = leaves == 25 ? 100 : leaves == 100 ? 400 : 25 }
                }
                .spacing(10)
                .alignment(horizontal: .center)

                Text("Layer one · a get")
                    .font(.size(11))
                    .textColor(Palette.subtle)

                ReaderBlock(counter: $counter, leaves: leaves)

                Text("Layer two · a channel")
                    .font(.size(11))
                    .textColor(Palette.subtle)

                ChannelBlock(counter: $counter, leaves: leaves)
            }
            .spacing(8)
        }

        /// The block wired to layer one: the number is read inside the closure, so a
        /// press describes every leaf again.
        private struct ReaderBlock: View {
            /// Borrowed, and READ inside this view's own closure - which is what
            /// makes that closure the reader and this whole block the price.
            @Binding var counter: Int

            let leaves: Int

            var body: some View {
                VStack {
                    // Read at the top of this closure, which makes it the reader: a press describes it again, every leaf
                    // below included, and the clock is read afresh.
                    let (shown, began) = (counter, ContinuousClock.now)

                    // The leaves in rows of 25: a stack wraps nothing, so the rows do.
                    ForEach(Array(stride(from: 0, to: leaves, by: 25))) { row in
                        HStack {
                            ForEach(Array(row ..< min(row + 25, leaves))) { index in
                                Rectangle()
                                    .fill(Palette.outline)
                                    .width(7)
                                    .height(14)
                                    .cornerRadius(2)
                                    .margin(1)
                                    .id(index)
                            }
                        }
                        .spacing(2)
                    }

                    HStack {
                        Text("Counter \(shown)")
                            .font(.size(13).weight(.bold))
                            .margin(horizontal: 6, vertical: 0)

                        // Built when the differ reaches it - after every leaf above,
                        // whose views a container builds only then.
                        Spent(since: began, views: leaves, named: "cost.described")

                        DebugInfoLabel()   // climbs on every press
                            .height(15)
                    }
                    .spacing(2)
                }
                .spacing(2)
            }
        }

        /// The same block wired to layer two: the number rides a channel, so +1
        /// builds nothing here and its clock stands still.
        private struct ChannelBlock: View {
            @Binding var counter: Int

            let leaves: Int

            var body: some View {
                VStack {
                    let began = ContinuousClock.now

                    // The leaves in rows of 25: a stack wraps nothing, so the rows do.
                    ForEach(Array(stride(from: 0, to: leaves, by: 25))) { row in
                        HStack {
                            ForEach(Array(row ..< min(row + 25, leaves))) { index in
                                Rectangle()
                                    .fill(Palette.outline)
                                    .width(7)
                                    .height(14)
                                    .cornerRadius(2)
                                    .margin(1)
                                    .id(index)
                            }
                        }
                        .spacing(2)
                    }

                    HStack {
                        Text($counter.convert { "Counter \($0)" })
                            .font(.size(13).weight(.bold))
                            .margin(horizontal: 6, vertical: 0)

                        // Built after every leaf above, as in the first block.
                        Spent(since: began, views: leaves, named: "cost.channelled")

                        DebugInfoLabel()   // stays at one on +1
                            .height(15)
                    }
                    .spacing(2)
                }
                .spacing(2)
            }
        }

        /// The clock read again where this view stands: after a block's leaves, so
        /// what it prints is their describe. A line at the bottom of the block's own
        /// closure would read it too early - a container builds its views only when
        /// the differ reaches it, after that closure has run.
        private struct Spent: View {
            /// The clock at the top of the block's closure.
            let began: ContinuousClock.Instant

            /// How many views stand above it.
            let views: Int

            /// What a test finds the words by.
            let name: String

            init(since began: ContinuousClock.Instant, views: Int, named name: String) {
                (self.began, self.views, self.name) = (began, views, name)
            }

            var body: some View {
                Text(took(began, views))
                    .font(.size(12))
                    .textColor(Palette.accent)
                    .height(15)
                    .accessibilityIdentifier(name)
            }
        }

        /// How long describing a block has taken so far, in microseconds.
        ///
        /// - Parameters:
        ///   - began: the clock at the top of the block's closure.
        ///   - views: how many views stand above the reading.
        /// - Returns: the sentence to print.
        private func took(_ began: ContinuousClock.Instant, _ views: Int) -> String {
            let spent = ContinuousClock.now - began
            let parts = spent.components
            let nanoseconds = parts.seconds * 1_000_000_000 + parts.attoseconds / 1_000_000_000

            return "\(views) views described in \(microseconds(nanoseconds)) µs"
        }

        /// Nanoseconds as microseconds, to one decimal - the unit a describe lands in.
        /// Written by hand, a formatter being Foundation's.
        ///
        /// - Parameter nanoseconds: what the clock answered.
        /// - Returns: the figure, without its unit.
        private func microseconds(_ nanoseconds: Int64) -> String {
            let tenths = (nanoseconds + 50) / 100

            return "\(tenths / 10).\(tenths % 10)"
        }
        """#,
        "LayerRows": #"""
        // Sources/Samples/Fundamentals/TwoLayersSample.swift
        /// The one value both rows show - held here, where it is shown.
        @State private var counter = 0

        var body: some View {
            // Each layer stands in a row of its own below, so each takes its
            // own reading.
            VStack {
                // Nothing here reads the count - a handler reads when it fires -
                // so this closure stands at one build however often you press.
                DebugInfoLabel()

                Button("+1") { counter += 1 }
                    .alignment(horizontal: .center)

                boxed("Layer one · a get") {
                    Text("Counter \(counter)")
                        .font(.size(20).weight(.bold))
                    DebugInfoLabel()   // climbs, "for counter"
                }

                boxed("Layer two · a channel") {
                    Text($counter.convert { "Counter \($0)" })
                        .font(.size(20).weight(.bold))
                    DebugInfoLabel()   // stays: "1 build, first time"
                }
            }
            .spacing(12)
        }

        /// One captioned row, its content in a closure of its own - which is what
        /// makes the reading inside it that row's alone.
        private func boxed<Content: Views>(_ caption: String, @ViewBuilder _ content: @escaping () -> Content) -> some View {
            ZStack {
                VStack {
                    Text(caption)
                        .font(.size(11))
                        .textColor(Palette.subtle)

                    VStack(content: content)
                        .spacing(4)
                }
                .spacing(6)
            }
            .style(.card)
            .padding(10)
            .shape(.roundedRectangle(8))
            .stroke(Palette.outline)
        }
        """#,
        "Layers": #"""
        // Sources/Samples/Layout/ZStackSample.swift
        @State private var redInFront = false

        var body: some View {
            VStack {
                // Left alone, the child written last is drawn on top; the higher
                // zIndex is nearer the front, and nothing moves.
                ZStack {
                    Rectangle()
                        .fill(Color(hex: 0xE53935))
                        .width(150)
                        .height(70)
                        .alignment(horizontal: .start)
                        .zIndex(redInFront ? 1 : 0)

                    Rectangle()
                        .fill(Color(hex: 0x1E88E5))
                        .width(150)
                        .height(70)
                        .alignment(horizontal: .end)
                        .zIndex(redInFront ? 0 : 1)
                }
                .height(70)
                .maximumWidth(240)
                .alignment(horizontal: .center)

                SwitchRow("Red in front", $redInFront)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "LayoutAxesSample": #"""
        // Sources/Samples/CustomLayout/LayoutAxesSample.swift
        /// THE PARAMETERS: five strips, each an axis of its own - which card stands in
        /// the middle of the strip.
        struct Strips: LayoutParameters {
            var free = 1.5
            var snapping = 1.0
            var endpoints = 0.0
            var round = 0.0
            var stepping = 0.0

            static var axes: [WritableKeyPath<Strips, Double>] {
                [\.free, \.snapping, \.endpoints, \.round, \.stepping]
            }
        }

        /// Each strip's declaration, shown over it.
        static let declarations = [
            "range: 0...3",
            "range: 0...3, snaps: [1, 2]",
            "range: 0...3, snaps: .endpoints",
            "range: 0...4, periodic: true",
            "range: 0...4, snaps: .every(1), periodic: true",
        ]

        /// The pictures on the cards: the gallery's groups'.
        static let pictures: [ImageSource] = [
            "cat_fundamentals.png", "cat_animation.png", "cat_layout.png", "cat_shapes.png",
            "cat_gestures.png", "cat_media.png", "cat_styles.png", "cat_text.png",
        ]

        /// What the layout places for each strip: its words, the frame in its
        /// middle a card rests in, and its four cards.
        enum Part: Hashable {
            case words(Int), frame(Int), card(Int, Int)
        }

        static let parts = declarations.indices.flatMap { strip in
            [Part.words(strip), .frame(strip)] + (0..<4).map { Part.card(strip, $0) }
        }

        /// Where the strips stand - handed on with `$`, never read in the body.
        @State private var strips = Strips()

        var body: some View {
            // ONE GESTURE: the hand dragged across, carrying the cards with it...
            let hand = InteractionGesture.translation(.horizontal, unit: .frontItem)

            return Grid {
                Layout(Self.parts, parameters: $strips) { part in
                    view(part)
                } placements: { context, strips in
                    Self.parts.map { place($0, strips, context.bounds) }
                }
                .interaction(.simultaneous([
                    // ...MOVES FIVE STRIPS, each resting its own way: anywhere
                    // between its ends, coming back only from past one...
                    .value($strips.free, gesture: hand).reversed(true).range(0...3),
                    // ...on a card - 1 or 2 - or on an end...
                    .value($strips.snapping, gesture: hand).reversed(true).range(0...3).snaps([1, 2]),
                    // ...on an end alone: the first card or the last...
                    .value($strips.endpoints, gesture: hand).reversed(true).range(0...3).snaps(.endpoints),
                    // ...round and round, anywhere - 4 is 0 a turn on...
                    .value($strips.round, gesture: hand).reversed(true).range(0...4).periodic(true),
                    // ...and round and round, a card at a time.
                    .value($strips.stepping, gesture: hand).reversed(true).range(0...4).periodic(true)
                        .snaps(.every(1)),
                ])
                // LET GO, the five go on together by one law.
                .release(.projected(.eased(.milliseconds(400)))))
            }
            .clipsContent(true)
            // THE LAW `strips` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.spring(response: .milliseconds(360), damping: 0.8), for: $strips)
        }

        /// The view for one part: words, a frame or a card.
        @ViewBuilder
        private func view(_ part: Part) -> some View {
            switch part {
            case .words(let strip):
                Text(Self.declarations[strip])
                    .font(.monospaced.size(11))
                    .textColor(Palette.subtle)
            case .frame:
                Rectangle()
                    .fill(Palette.field)
                    .cornerRadius(10)
            case .card(let strip, let index):
                ZStack { Image(Self.pictures[(strip + index) % Self.pictures.count]).contentMode(.fill) }
                    .shape(.roundedRectangle(8))
                    .clipsContent(true)
            }
        }

        /// Where one part stands: a row a strip down the room, its words over it
        /// and its frame in its middle; each card as far from the middle as its
        /// strip's axis says - on a strip that comes round, the turn nearest the
        /// middle, fading out at the strip's ends.
        private func place(_ part: Part, _ strips: Strips, _ room: Rect) -> Placement {
            let row = min(room.height / 5, 104)
            let height = row - 34
            let width = height * 0.75
            let top = (room.height - 5 * row) / 2

            switch part {
            case .words(let strip):
                return Placement(Rect(x: 16, y: top + Double(strip) * row + 4, width: room.width - 32, height: 16))
            case .frame(let strip):
                return Placement(Rect(
                    x: room.width / 2 - width / 2 - 4, y: top + Double(strip) * row + 20, width: width + 8, height: height + 8))
            case .card(let strip, let index):
                let along = Double(index) - strips[keyPath: Strips.axes[strip]]
                let comesRound = strip >= 3
                let step = comesRound ? along - ((along + 2) / 4).rounded(.down) * 4 : along

                return Placement(
                    Rect(x: room.width / 2 + step * (width + 10) - width / 2, y: top + Double(strip) * row + 24, width: width, height: height),
                    opacity: comesRound ? min(max((2 - abs(step)) * 2, 0), 1) : 1,
                    zIndex: 1)
            }
        }
        """#,
        "LayoutDirectionSample": #"""
        // Sources/Samples/Layout/LayoutDirectionSample.swift
        var body: some View {
            VStack {
                row("leftToRight", .leftToRight)
                row("rightToLeft", .rightToLeft)
                row("inherited", .inherited)
            }
            .spacing(16)
        }

        /// One row laid out each way, with the value that produced it.
        private func row(_ caption: String, _ direction: LayoutDirection) -> some View {
            VStack {
                Text(caption)
                    .font(.size(11))
                    .textColor(Palette.subtle)

                // Laid out the way `direction` says - at `.inherited`, the way the
                // view above it is.
                HStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .width(60)
                        .height(20)

                    Text("First")
                    Text("Second")
                }
                .spacing(10)
                .layoutDirection(direction)
            }
            .spacing(6)
        }
        """#,
        "LayoutKeyframesSample": #"""
        // Sources/Samples/CustomLayout/LayoutKeyframesSample.swift
        import StateUIFoundation

        /// One card: its name, which is its identity, its color and its icon.
        struct Card {
            let name: String
            let color: Color
            let icon: ImageSource
        }

        /// The cards, dealt in this order.
        static let cards = [
            Card(name: "Mural", color: Color(hex: 0x7C3AED), icon: .star),
            Card(name: "Nebula", color: Color(hex: 0x2563EB), icon: .heart),
            Card(name: "Ridge", color: Color(hex: 0x0D9488), icon: .home),
            Card(name: "Bloom", color: Color(hex: 0xD97706), icon: .calendar),
            Card(name: "Tide", color: Color(hex: 0xDB2777), icon: .mail),
            Card(name: "Prism", color: Color(hex: 0x4F46E5), icon: .settings),
            Card(name: "Grove", color: Color(hex: 0x16A34A), icon: .person),
            Card(name: "Ember", color: Color(hex: 0xDC2626), icon: .play),
            Card(name: "Dune", color: Color(hex: 0xCA8A04), icon: .clock),
        ]

        /// Which layout stands: 0 the ring, 1 the grid - the one it opens on, in
        /// the middle - 2 the pile; handed on with `$`, never read in the body.
        @State private var arrangement = 1.0

        /// Whether the cards go between the layouts by a smooth curve rather than
        /// straight: read in the body.
        @State private var smooth = false

        /// Whether the hand moves through the layouts too, or the buttons alone.
        @State private var byHand = true

        var body: some View {
            Grid {
                Grid {
                    cards
                }
                .gridRow(0)
                .clipsContent(true)

                // A WRITE TRAVELS: from the ring to the pile, the cards pass the grid.
                HStack {
                    Button("Ring") { arrangement = 0 }
                    Button("Grid") { arrangement = 1 }
                    Button("Pile") { arrangement = 2 }
                }
                .spacing(8)
                .alignment(horizontal: .center)
                .gridRow(1)

                SwitchRow("Smooth curve", $smooth)
                    .alignment(horizontal: .center)
                    .gridRow(2)

                SwitchRow("The hand moves it", $byHand)
                    .alignment(horizontal: .center)
                    .gridRow(3)
            }
            .rows(.fill, .automatic, .automatic, .automatic)
            .rowSpacing(10)
            // THE LAW `arrangement` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.eased(.milliseconds(700), curve: .cubicInOut), for: $arrangement)
        }

        /// The cards: one arithmetic, asked at the keyframes alone.
        private var cards: some View {
            Layout(Self.cards, id: \.name, parameters: $arrangement) { card in
                face(card)
            } placements: { context, arrangement in
                // ASKED AT 0, 1 AND 2 ALONE, each answering a whole layout.
                [ring(context.bounds), grid(context.bounds), pile(context.bounds)][Int(arrangement)]
            }
            // THREE LAYOUTS, A KEYFRAME EACH: the arithmetic is asked at 0, 1
            // and 2 alone, whoever moves the number.
            .axis(range: 0...2, keyframes: .every(1))
            // THE HAND MOVES THROUGH THE THREE, resting on each - or, with no
            // interaction, the buttons alone move it.
            .interaction(byHand
                ? .value($arrangement, gesture: .translation(.horizontal, unit: .points(260)))
                    .reversed(true)
                    .range(0...2)
                    .snaps(.every(1))
                    .release(.projected(.eased(.milliseconds(400))))
                : nil)
            // BETWEEN THEM each card goes straight, or by a curve its neighbors
            // shape.
            .interpolation(smooth ? LayoutCurve.catmullRom : .linear)
        }

        /// How large a card is in every layout - the size the grid's cells allow -
        /// so a layout changes its scale, never its size.
        private func size(in room: Rect) -> (width: Double, height: Double) {
            let width = min(room.width / 3 * 0.86, room.height / 3 * 0.86 / 1.4, 130)
            return (width, width * 1.4)
        }

        /// A RING, smaller, the first card at the top.
        private func ring(_ room: Rect) -> [Placement] {
            let (width, height) = size(in: room)
            let radius = min(room.width, room.height) / 2 - height * 0.62 / 2 - 8

            return Self.cards.indices.map { index in
                let angle = Double(index) / Double(Self.cards.count) * 2 * .pi
                return Placement(
                    Rect(
                        x: room.width / 2 + sin(angle) * radius - width / 2,
                        y: room.height / 2 - cos(angle) * radius - height / 2,
                        width: width, height: height),
                    transform: .scale(0.62))
            }
        }

        /// A GRID of three by three, filling the room.
        private func grid(_ room: Rect) -> [Placement] {
            let (width, height) = size(in: room)

            return Self.cards.indices.map { index in
                let (row, column) = index.quotientAndRemainder(dividingBy: 3)
                return Placement(Rect(
                    x: room.width / 3 * (Double(column) + 0.5) - width / 2,
                    y: room.height / 3 * (Double(row) + 0.5) - height / 2,
                    width: width, height: height))
            }
        }

        /// A PILE in the middle, each card turned a little, the last on top.
        private func pile(_ room: Rect) -> [Placement] {
            let (width, height) = size(in: room)

            return Self.cards.indices.map { index in
                let step = Double(index) - Double(Self.cards.count - 1) / 2
                return Placement(
                    Rect(x: room.width / 2 - width / 2 + step * 3, y: room.height / 2 - height / 2 - step * 2, width: width, height: height),
                    transform: .rotate(step * 4).scale(1.1),
                    zIndex: index)
            }
        }

        /// One card's face: its color, its icon on a disc, and its name.
        private func face(_ card: Card) -> some View {
            ZStack {
                Rectangle()
                    .fill(card.color)
                    .cornerRadius(14)

                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.white)
                            .cornerRadius(22)
                            .opacity(0.3)

                        Image(card.icon)
                            .width(24)
                            .height(24)
                            .alignment(horizontal: .center, vertical: .center)
                    }
                    .width(44)
                    .height(44)
                    .alignment(horizontal: .center)

                    Text(card.name)
                        .font(.size(15).weight(.bold))
                        .textColor(Palette.onBrand)
                        .alignment(horizontal: .center)
                }
                .spacing(8)
                .alignment(vertical: .center)
            }
        }
        """#,
        "LayoutParametersSample": #"""
        // Sources/Samples/CustomLayout/LayoutParametersSample.swift
        /// THE PARAMETERS: two numbers, each moved on its own - the turn by the hand,
        /// the spread by the switch.
        struct Deal: LayoutParameters {
            /// Which card is at the front.
            var turn = 2.0

            /// How far the cards are fanned out: 0 a pile, 1 an arc.
            var spread = 0.0

            static var axes: [WritableKeyPath<Deal, Double>] { [\.turn, \.spread] }
        }

        /// One card: its name, its color and its icon.
        struct Card {
            let name: String
            let color: Color
            let icon: ImageSource
        }

        /// The cards, dealt in this order.
        static let cards = [
            Card(name: "Mural", color: Color(hex: 0x7C3AED), icon: .star),
            Card(name: "Nebula", color: Color(hex: 0x2563EB), icon: .heart),
            Card(name: "Ridge", color: Color(hex: 0x0D9488), icon: .home),
            Card(name: "Bloom", color: Color(hex: 0xD97706), icon: .calendar),
            Card(name: "Tide", color: Color(hex: 0xDB2777), icon: .mail),
        ]

        /// Where the run stands on both axes - handed on with `$`, never read in
        /// the body.
        @State private var deal = Deal()

        /// The switch's own value: what the body reads.
        @State private var fanned = false

        var body: some View {
            Grid {
                Grid {
                    cards
                }
                .gridRow(0)
                .clipsContent(true)

                SwitchRow("Fan out", $fanned)
                    .onToggled { fanning in
                        // ONE AXIS WRITTEN: the spread travels there, and a turn
                        // under way goes on as it was.
                        deal.spread = fanning ? 1 : 0
                    }
                .alignment(horizontal: .center)
                .gridRow(1)
            }
            .rows(.fill, .automatic)
            .rowSpacing(10)
            // THE LAW `deal` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.eased(.milliseconds(600)), for: $deal)
        }

        /// The cards, placed from both axes of the parameters.
        private var cards: some View {
            Layout(Array(Self.cards.indices), parameters: $deal) { index in
                face(index)
            } placements: { context, deal in
                Self.cards.indices.map { place($0, deal, context.bounds) }
            }
            // THE HAND MOVES THE TURN ALONE, ninety points a card, resting on a
            // card; the spread has no hand, so the interaction says nothing of it.
            .interaction(
                .value($deal.turn, gesture: .translation(.horizontal, unit: .points(90)))
                    .reversed(true)
                    .range(0...Double(Self.cards.count - 1))
                    .snaps(.every(1))
                    .release(.projected(.eased(.milliseconds(400)))))
        }

        /// Where one card stands: between a pile and an arc by the spread, the
        /// card at the front in the middle either way.
        private func place(_ index: Int, _ deal: Deal, _ room: Rect) -> Placement {
            let step = Double(index) - deal.turn
            let width = min(room.width * 0.36, room.height * 0.5, 150)
            let height = width * 1.4

            // A PILE leaves each card a few points behind the one in front; an ARC
            // sets it most of a card along, lower and turned with the curve.
            let pile = 1 - deal.spread
            let across = step * (10 * pile + width * 0.75 * deal.spread)
            let down = abs(step) * (-6 * pile + width * 0.12 * deal.spread)

            return Placement(
                Rect(x: room.width / 2 - width / 2 + across, y: room.height / 2 - height / 2 + down, width: width, height: height),
                transform: .rotate(step * 10 * deal.spread).scale(1 - min(abs(step), 3) * 0.06),
                zIndex: 100 - Int(min(abs(step), 9) * 10))
        }

        /// One card's face: its color, its icon on a disc, and its name.
        private func face(_ index: Int) -> some View {
            let card = Self.cards[index]

            return ZStack {
                Rectangle()
                    .fill(card.color)
                    .cornerRadius(16)

                VStack {
                    ZStack {
                        Rectangle()
                            .fill(.white)
                            .cornerRadius(28)
                            .opacity(0.3)

                        Image(card.icon)
                            .width(31)
                            .height(31)
                            .alignment(horizontal: .center, vertical: .center)
                    }
                    .width(56)
                    .height(56)
                    .alignment(horizontal: .center)

                    Text(card.name)
                        .font(.size(18).weight(.bold))
                        .textColor(Palette.onBrand)
                        .alignment(horizontal: .center)
                }
                .spacing(10)
                .alignment(vertical: .center)
            }
        }
        """#,
        "LayoutSample": #"""
        // Sources/Samples/CustomLayout/LayoutSample.swift
        import StateUIFoundation

        /// The cards: the gallery's groups, each its name and its picture as the
        /// home page shows it.
        static let cards: [Card] = [
            Card(name: "Layout", art: "cat_layout.png"),
            Card(name: "Custom Layout", art: "cat_customlayout.png"),
            Card(name: "Styles", art: "cat_styles.png"),
            Card(name: "Shapes", art: "cat_shapes.png"),
            Card(name: "Media", art: "cat_media.png"),
            Card(name: "Navigation", art: "cat_navigation.png"),
            Card(name: "Date & time", art: "cat_datetime.png"),
            Card(name: "Fundamentals", art: "cat_fundamentals.png"),
            Card(name: "Animation", art: "cat_animation.png"),
            Card(name: "Gestures", art: "cat_gestures.png"),
        ]

        /// One card's face.
        struct Card {
            let name: String
            let art: ImageSource
        }

        /// What the ring places: every card, and a dot for each at the board's
        /// foot - one arithmetic for both, so the dots move with the cards.
        enum Piece: Hashable {
            case card(Int)
            case dot(Int)
        }

        static let pieces = cards.indices.map(Piece.card) + cards.indices.map(Piece.dot)

        /// How big the place a card stands in is - what the ring is worked out
        /// from - and how big the card is drawn in it.
        static let width = 176.0
        static let height = 248.0
        static let card = 0.8

        /// How far the eye stands from the ring's front, in radii: the nearer it
        /// stands, the smaller a card at the back is drawn.
        static let eye = 1.6

        /// How far below the horizon the front card stands, in card heights: the
        /// higher the eye above the ring, the more of the far cards it sees.
        static let above = 1.9

        /// How tall the whole ring stands, in card heights: the back card's top to
        /// the front card's foot.
        static var ringHeight: Double { above - back * (above - 1) }

        /// How big the card at the back is drawn, against the one at the front.
        static var back: Double { eye / (eye + 2) }

        /// HOW A THROW GOES ON - any motion: how far a throw carries, and the
        /// curve it slows on.
        enum Throwing: CaseIterable, Hashable {
            case easeOut, glide, spring, bounce, short

            var law: MotionLaw {
                switch self {
                case .easeOut: .eased(.milliseconds(400))
                case .glide: .glide(longest: .milliseconds(600))
                case .spring: .spring(response: .milliseconds(400), damping: 0.8)
                case .bounce: .eased(.milliseconds(600), curve: .backOut)
                case .short: .eased(.milliseconds(200))
                }
            }

            var title: String {
                switch self {
                case .easeOut: "Ease out"
                case .glide: "Glide"
                case .spring: "Spring"
                case .bounce: "Bounce"
                case .short: "Short"
                }
            }
        }

        /// Which of them the ring is thrown by.
        @State private var throwing = Throwing.easeOut

        /// Whether the board is laid out right to left, and whether the ring
        /// turns with it or keeps the shape its arithmetic writes.
        @State private var rightToLeft = false
        @State private var mirrored = true

        /// Whether each card follows its place as a body, lagging as the ring
        /// turns and swaying back onto it.
        @State private var swaying = true

        /// Whether the ring grows as it turns - the cards flung outward, as a
        /// weight on a string is - read by the engine below, never the body.
        @State private var flungOut = true

        /// How far the ring is flung out, worked out of how fast it turns by an
        /// engine on each frame, and followed by the arithmetic.
        @State private var flung = 0.0

        /// Whether the ring turns by itself, a card every two seconds - a write of
        /// the program - and whether such a write waits for a hand holding the ring.
        @State private var turning = false
        @State private var waits = true
        @State private var beat = Ticker(every: .seconds(2))

        /// The card the ring last came to rest on - every card and the ring
        /// still - told once each rest.
        @State private var rested = LayoutSample.cards.count / 2

        /// WHICH CARD IS AT THE FRONT - the parameters, two-way: `Back` and `Next`
        /// write it and the ring travels there, under the motion said here; the
        /// hand names the card it passes and the one it comes to rest on. It
        /// starts on the middle card, and it has no end: a turn on, it is the same
        /// card again.
        @State private var turn =
            Double(LayoutSample.cards.count / 2)

        /// The device - a phone's cards carry their names alone, smaller.
        @Environment(\.device) private var device

        var body: some View {
            // A GRID rather than a stack: the board takes whatever room is left
            // over, which a stack cannot give a child - and a ring wants it all.
            Grid {
                Grid {
                    // THE CARDS, and what moves them - the whole of the example.
                    ring

                    // The ring turns for no build at all: the label says so, at
                    // the board's top corner.
                    DebugInfoLabel()
                        .alignment(horizontal: .end, vertical: .top)
                        .margin(8)
                }
                .layoutDirection(rightToLeft ? .rightToLeft : .inherited)
                .gridRow(0)
                // The cards stay ON the board: one turned far out in a small room
                // is cut at the board's edge rather than painted over the page.
                .clipsContent(true)

                // WHERE THE RING CAME TO REST, told once it is still.
                Text("At rest on \(Self.cards[rested].name)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .alignment(horizontal: .center)
                    .gridRow(1)

                HStack {
                    Button("Back") { move(-1) }
                        .margin(horizontal: 4, vertical: 0)

                    Button("Next") { move(1) }
                        .margin(horizontal: 4, vertical: 0)

                }
                .spacing(8)
                .alignment(horizontal: .center)
                .gridRow(2)

                Picker(Throwing.allCases, selection: $throwing) { $0.title }
                    .alignment(horizontal: .center)
                    .gridRow(3)

                HStack {
                    SwitchRow("Right to left", $rightToLeft)

                    SwitchRow("Mirrored", $mirrored)

                    SwitchRow("Cards sway", $swaying)

                    SwitchRow("Flung outward", $flungOut)

                    // THE PROGRAM TURNS THE RING TOO: hold it as a card is due.
                    SwitchRow("Turns by itself", $turning)
                        .onToggled { on in
                            beat.onTick = { move(1) }
                            if on { beat.start() } else { beat.stop() }
                        }

                    SwitchRow("Waits for the hand", $waits)
                }
                .spacing(16)
                // On a narrow screen the switches go on onto further lines, each
                // line in the middle.
                .wraps(true)
                .lineAlignment(.center)
                .lineSpacing(8)
                .alignment(horizontal: .center)
                .gridRow(4)
            }
            .rows(.fill, .automatic, .automatic, .automatic, .automatic)
            .rowSpacing(10)
            .onDestroying { beat.stop() }
            // THE LAW `turn` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.eased(.milliseconds(300)), for: $turn)
        }

        /// The ring of cards and its dots, placed by the arithmetic below.
        private var ring: some View {
            Layout(Self.pieces, parameters: $turn) { piece in
                switch piece {
                case .card(let index):
                    // A BODY FOLLOWING ITS PLACE: carried by the ring, the card lags
                    // behind as it turns, swings past where the turn stops and
                    // settles back onto its place.
                    if swaying {
                        face(Self.cards[index])
                            .layoutBody(.followsLayout(response: .milliseconds(420), damping: 0.55))
                    } else {
                        face(Self.cards[index])
                    }
                case .dot:
                    Rectangle()
                        .fill(Palette.text)
                        .cornerRadius(3)
                }
            } placements: { context, turn in
                // THE WHOLE LAYOUT, run on the display's own frames whenever the
                // room or the parameters have moved, with no view built.
                // FLUNG OUTWARD, the ring grows with how fast it turns: a number
                // an engine works out of the turn's speed, which this follows.
                return Self.cards.indices.map { place($0, turn, context.bounds, flung: flung) }
                    + Self.cards.indices.map { dot($0, turn, context.bounds) }
            }
            // THE HAND OVER THE CARDS: a finger or a pointer dragged, a trackpad's
            // two fingers and a wheel all turn the ring, carrying the card in
            // front with them, and let go with speed it goes on to the card
            // nearest where the throw would end. It rests on a card, never
            // between two - and comes round, a turn of the range bringing every
            // card back.
            .interaction(
                .value($turn, gesture: .translation(.horizontal, unit: .frontItem))
                    // A growing turn moves the cards left.
                    .reversed(true)
                    .range(0...Double(Self.cards.count))
                    .periodic(true)
                    .snaps(.every(1))
                    .release(.projected(throwing.law))
                    // A CARD THE PROGRAM TURNS TO WHILE THE HAND HOLDS THE RING:
                    // waiting, the ring stays under the hand and goes there once
                    // let go; otherwise the write takes the ring from the hand.
                    .programWrites(waits ? .deferLatest : .interrupt))
            // WHAT `shade` IN THE ARITHMETIC BELOW IS WORN BY: one view, drawn
            // over every card, wearing the card's own corners - which is why it is
            // the application's to give and not the library's to draw.
            .shade {
                Rectangle()
                    .fill(Color(hex: 0x000000))
                    .cornerRadius(16)
            }
            // AT REST - the ring and every card still - it says where, once.
            .onSettled { turned in
                let count = Self.cards.count
                rested = ((Int(turned.rounded()) % count) + count) % count
            }
            // RIGHT TO LEFT, MIRRORED: the ring turns about the board's middle,
            // the arithmetic above still written left to right, and the hand turns
            // it the mirror's way. Not mirrored, it keeps the shape it is written in.
            .mirrorsRightToLeft(mirrored)
            // THE SPEED OF THE TURN, HANDED TO AN ENGINE before each frame is
            // shown: what it writes, the arithmetic follows on that same frame.
            .following($flung)
            .engine(sampling: $turn) { _, turn in
                let next = flungOut ? min(abs(turn.velocity) * 0.05, 0.35) : 0
                if flung != next { flung = next }
                return .wait
            }
        }

        /// A card either way, from a button: the ring travels there, and the
        /// arithmetic follows it frame by frame - past the last card to the first.
        private func move(_ by: Int) {
            turn += Double(by)
        }

        /// One card's face - a picture and its name, and nothing at all about where
        /// the card is or which way it faces. That is the placement's, and keeping
        /// the two apart is what lets one run of cards be turned into any shape.
        private func face(_ card: Card) -> some View {
            let phone = device.info.formFactor == .phone

            return ZStack {
                Grid {
                    Image(card.art)
                        .contentMode(.fill)

                    VStack {
                        // ONE LINE, whatever the card's width: a caption that
                        // wrapped would change the picture's height with it.
                        Text(card.name)
                            .font(.size(phone ? 14 : 18).weight(.bold))
                            .textColor(Palette.onBrand)
                            .lineBreak(.tailTruncation)

                        // A phone's small card carries its name alone.
                        if !phone {
                            Text("Placed by arithmetic")
                                .font(.size(10))
                                .textColor(Palette.onBrand)
                                .opacity(0.8)
                                .lineBreak(.tailTruncation)
                        }
                    }
                    .padding(horizontal: phone ? 10 : 12, vertical: phone ? 8 : 10)
                    .spacing(1)
                    // A dark strip under the words, so a caption reads over a
                    // picture of any color.
                    .background(Color(hex: 0x000000, opacity: 0.7))
                    .alignment(vertical: .bottom)
                }
                // THE PICTURE IS CUT AT THE CARD'S EDGE: a picture told to FILL
                // the card is cut at its own room - the Web's reaches two points
                // past it - so the grid holding it - a layout, with edges to cut
                // at - cuts it there.
                .clipsContent(true)
            }
            .style(.card)
            .lineWidth(0)
            .shape(.roundedRectangle(16))
        }

        /// How big the cards are in THIS room, as a multiple of the size above -
        /// what every distance below scales with.
        ///
        /// BOTH AXES: the ring spread to either side takes the room's width, and
        /// the ring seen from above - the back card's top to the front card's foot
        /// - its height above the dots; the smaller of the two answers, so a
        /// window grown taller draws a bigger ring and a phone on its side -
        /// plenty of width, almost no height - is answered by the height.
        private func fit(in room: Rect) -> Double {
            max(
                min(
                    1.375,
                    (room.width * 0.4 - 6) / Self.width,
                    (room.height - 46) / (Self.height * Self.ringHeight)),
                0.1)
        }

        /// A RING IN SPACE, turned to `at` - the cards standing upright on a
        /// circle that lies flat, seen from in front and above, the chosen card
        /// nearest the eye. The whole of the layout.
        private func place(_ index: Int, _ at: Double, _ room: Rect, flung: Double = 0) -> Placement {
            let count = Self.cards.count
            let fit = fit(in: room)
            let step = Double(index) - at
            let angle = step / Double(max(count, 1)) * 2 * .pi
            let wide = Self.width * fit
            let tall = Self.height * fit

            // PERSPECTIVE: how big a card is drawn - 1 at the front, under half at
            // the back - which also says how near the middle it stands and how far
            // below the horizon its foot is.
            let drawn = Self.eye / (Self.eye + 1 - cos(angle))

            // The circle as wide as the room lets the cards spread, and the horizon
            // where the whole ring - the back card's top to the front card's foot -
            // stands in the middle of the room above the dots.
            let radius = min(wide * 1.75, (room.width / 2 - 8 - wide * 0.33) / 0.65)
            let horizon = (room.height - 30 - tall * Self.ringHeight) / 2 - tall * Self.back * (Self.above - 1)
            // Flung outward, every card farther from the ring's middle - across,
            // and nearer or farther from the eye.
            let across = room.width / 2 + sin(angle) * radius * drawn * (1 + flung)
            let foot = horizon + tall * Self.above * (1 + (drawn - 1) * (1 + flung))

            // THE CARD AT ITS OWN SIZE, a little smaller than its place, standing
            // on the ring where its place does.
            let (cardWide, cardTall) = (wide * Self.card, tall * Self.card)

            return Placement(
                // Scaled about its middle to how big it is drawn - its words scale
                // with it rather than wrapping anew.
                Rect(x: across - cardWide / 2, y: foot - cardTall * drawn / 2 - cardTall / 2, width: cardWide, height: cardTall),
                transform: .scale(drawn),
                // THE FAR CARDS DARKEN. `shade` is the opacity of the view the
                // layout was given by `.shade(_:)` - nothing at all without one -
                // and here it is how far back the card stands. A FADE would show
                // the card behind it, which on a ring is every other card.
                shade: min((1 - drawn) * 1.1, 0.55),
                // The nearer card is drawn over the farther one.
                zIndex: Int(cos(angle) * 1000))
        }

        /// One dot at the board's foot, saying which card is at the front by a
        /// fade - over every card.
        private func dot(_ index: Int, _ at: Double, _ room: Rect) -> Placement {
            let count = Self.cards.count

            return Placement(
                Rect(
                    x: room.width / 2 + (Double(index) - Double(count - 1) / 2) * 13 - 3,
                    y: room.height - 16,
                    width: 6,
                    height: 6),
                // THE RING COMES ROUND: how far a card is from the front is taken
                // the short way, a turn on or back.
                opacity: 0.25 + 0.75 * chosen((Double(index) - at).remainder(dividingBy: Double(count))),
                zIndex: 2000)
        }

        /// How much of "the chosen one" a card is: 1 at the front, nothing a card
        /// away, and part way between while the ring is moving - which is what
        /// makes the emphasis cross over rather than jump.
        private func chosen(_ step: Double) -> Double {
            max(0, 1 - abs(step))
        }

        """#,
        "LifecycleSample": #"""
        // Sources/Samples/Windows/LifecycleSample.swift
        /// The window's log, kept by its gallery window. It is written by `MainPage`
        /// as the window is made and by `WindowPhaseLog` as its phase moves - see
        /// WindowLog.swift - and this sample only reads it.
        let log: WindowLog

        var body: some View {
            VStack {
                Text("What the window has said so far, newest last:")
                    .font(.size(14))
                    .textColor(Palette.subtle)

                VStack {
                    DebugInfoLabel()

                    if log.events.isEmpty {
                        Text("nothing yet - switch away and back")
                            .font(.size(15))
                            .textColor(Palette.subtle)
                    }

                    ForEach(log.events) { row in
                        Text(row)
                            .font(.size(15))
                    }
                }
                .spacing(4)
            }
            .spacing(12)
        }
        """#,
        "LifetimeSample": #"""
        // Sources/Samples/Fundamentals/LifetimeSample.swift
        /// Whether the card is in the tree at all.
        @State private var shown = true

        /// The card's identity - a new one is a new card.
        @State private var identity = 1

        /// How often the page was built again on purpose, which carries the card,
        /// built with the same inputs, and creates nothing.
        @State private var builds = 0

        /// What the cards have said, oldest first.
        @State private var log: [String] = []

        var body: some View {
            VStack {
                // The switch and both buttons build this closure again. Build this
                // again changes nothing the card is built with, so it carries the
                // card and creates nothing.
                DebugInfoLabel()

                SwitchRow("Show the card", $shown)

                HStack {
                    Button("A new card") { identity += 1 }
                        .font(.size(13))
                        .padding(horizontal: 16, vertical: 6)

                    Button("Build this again · \(builds)") { builds += 1 }
                        .font(.size(13))
                        .padding(horizontal: 16, vertical: 6)
                }
                .spacing(10)
                .wraps(true)

                if shown {
                    // A new identity is a new card: the one on screen is
                    // destroyed, and this one created.
                    LifetimeCard(number: identity, log: $log)
                        .id(identity)
                }

                VStack {
                    if log.isEmpty {
                        Text("nothing yet")
                            .font(.size(14))
                            .textColor(Palette.subtle)
                    }

                    ForEach(Array(log.suffix(6))) { line in
                        Text(line)
                            .font(.monospaced.size(14))
                    }
                }
                .spacing(4)
            }
            .spacing(12)
        }

        /// A card that says when it comes and goes, counting its own taps.
        private struct LifetimeCard: View {
            let number: Int
            @Binding var log: [String]
            @State private var taps = 0

            var body: some View {
                // A card, not one more button: taller, and an outline alone.
                Button("Card \(number) · tapped \(taps)") { taps += 1 }
                    .font(.size(15))
                    .textColor(Palette.accent)
                    .background(.transparent)
                    .stroke(Palette.accent)
                    .lineWidth(1.5)
                    .shape(.roundedRectangle(14))
                    .padding(horizontal: 32, vertical: 36)
                    .alignment(horizontal: .center)
                    // Once, as the render that brings the card in has walked the
                    // tree - its state and its environment are there to use.
                    .onCreated {
                        log.append("\(log.count + 1) · card \(number) created")
                    }
                    // Once, as the render that leaves it out has walked the tree -
                    // and its state still answers, which is what saving needs.
                    .onDestroying {
                        log.append("\(log.count + 1) · card \(number) destroying, tapped \(taps)")
                    }
            }
        }
        """#,
        "LightTableSample": #"""
        // Sources/Samples/CustomLayout/LightTableSample.swift
        /// THE PARAMETERS: which photo the table is centered on, across and down, how
        /// near it stands, and how far the photos are turned - a turn a unit.
        struct Table: LayoutParameters {
            var x = 1.0
            var y = 1.0
            var zoom = 0.45
            var turn = 0.0

            static var axes: [WritableKeyPath<Table, Double>] { [\.x, \.y, \.zoom, \.turn] }
        }

        /// The photos, three by three: the gallery's groups' pictures.
        static let photos: [ImageSource] = [
            "cat_fundamentals.png", "cat_driven.png", "cat_state.png",
            "cat_animation.png", "cat_basicinput.png", "cat_text.png",
            "cat_layout.png", "cat_styles.png", "cat_shapes.png",
        ]

        /// Where the table stands on every axis - handed on with `$`, never read
        /// in the body.
        @State private var table = Table()

        /// Whether the table rests on a photo and the photos on a quarter turn:
        /// read in the body, so the switch declares the axes again.
        @State private var snaps = true

        var body: some View {
            Grid {
                // THE TABLE CUTS ITS PHOTOS AT ITS EDGE, as every layout can.
                photosOnTheTable
                    .clipsContent(true)
                    .gridRow(0)

                // SNAPS ARE THE HAND'S: switched on, the table stays where it
                // stands - a finger on it holds on - and the next move or throw
                // comes to rest on a photo and a quarter turn.
                SwitchRow("Snap", $snaps)
                    .alignment(horizontal: .center)
                .gridRow(1)

                // THE PROGRAM MOVES ONE COORDINATE: the zoom travels, the pan and
                // the turn stay as they stand - no model of its own for each.
                Button("Closer") { table.zoom = 1 }
                    .alignment(horizontal: .center)
                    .gridRow(2)

                // A CONTROL ON A FIELD IS THAT AXIS: the thumb follows the fingers
                // and the button frame for frame, and dragging it brings the table
                // nearer without moving it across.
                Slider($table.zoom)
                    .accessibilityIdentifier("lightTable.zoom")
                    .accessibilityLabel("Zoom")
                    .minimum(0.45)
                    .maximum(1)
                    .gridRow(3)
            }
            .rows(.fill, .automatic, .automatic, .automatic)
            .rowSpacing(10)
            // THE LAW `table` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.spring(response: .milliseconds(420), damping: 0.82), for: $table)
        }

        /// The photos, placed from every axis of the table.
        private var photosOnTheTable: some LayoutElement {
            Layout(Self.photos, parameters: $table) { photo in
                ZStack { Image(photo).contentMode(.fill) }
                    .shape(.roundedRectangle(12))
                    .clipsContent(true)
            } placements: { context, table in
                Self.photos.indices.map { place($0, table, context.bounds) }
            }
            .interaction(.simultaneous([
                // ONE FINGER OR TWO MOVE THE TABLE every way - one number moved
                // across, one down - resting on a photo, or, not snapping,
                // anywhere...
                .value($table.x, gesture: .translation(.horizontal, unit: .frontItem))
                    .reversed(true).range(0...2).snaps(snaps ? .every(1) : nil),
                .value($table.y, gesture: .translation(.vertical, unit: .frontItem))
                    .reversed(true).range(0...2).snaps(snaps ? .every(1) : nil),
                // ...while TWO SPREAD it anywhere from the whole table to one
                // photo, coming back only from past either end...
                .value($table.zoom, gesture: .magnification)
                    .range(0.45...1),
                // ...and TURN the photos a quarter at a time, or freely, round
                // and round.
                .value($table.turn, gesture: .rotation(degreesPerUnit: 360))
                    .range(0...1).periodic(true).snaps(snaps ? .every(0.25) : nil),
            ])
            // LET GO, every number goes on by one law.
            .release(.projected(.eased(.milliseconds(400)))))
        }

        /// Where the photo at `index` lies: its square of the table, a photo's
        /// width and a gap apart, the photo the table is centered on in the middle
        /// of the room - all as near as the table stands, the whole table in the
        /// room at its farthest - turned in its place.
        private func place(_ index: Int, _ table: Table, _ room: Rect) -> Placement {
            let side = min(room.width, room.height) * 0.65 * table.zoom
            let pitch = side * 1.12
            let (row, column) = index.quotientAndRemainder(dividingBy: 3)
            let x = room.width / 2 + (Double(column) - table.x) * pitch
            let y = room.height / 2 + (Double(row) - table.y) * pitch

            return Placement(
                Rect(x: x - side / 2, y: y - side / 2, width: side, height: side),
                transform: .rotate(table.turn * 360))
        }
        """#,
        "LinkSample": #"""
        // Sources/Samples/BasicInput/LinkSample.swift
        @State private var page = "https://www.swift.org"
        @State private var opened = 0
        @State private var enabled = true

        static let pages = ["https://www.swift.org", "https://developer.apple.com", "https://developer.android.com"]

        var body: some View {
            VStack {
                Link("Swift's home page", address: "https://www.swift.org")
                    .isEnabled(enabled)
                    .onClicked { opened += 1 }

                Link("Write to us", address: "mailto:hello@example.com")
                    .isEnabled(enabled)
                    .onClicked { opened += 1 }

                // Its words and its address are carried from the state: choosing
                // another page changes what the link says and where it leads,
                // with no render of this view.
                Link($page, address: $page)
                    .isEnabled(enabled)
                    .onClicked { opened += 1 }

                Picker(Self.pages, selection: $page) { $0 }
                    .placeholder("Page")

                // A link in a box, a picture beside its words: its look is a keyed style, and it opens its address still.
                Link(address: "https://github.com/swiftlang/swift") { Label("Swift on GitHub", icon: .link) }
                    .style(.boxed)
                    .isEnabled(enabled)
                    .onClicked { opened += 1 }

                // An action as its words alone: a keyed style takes its box away, and it stays a button.
                Button("Start the count again") { opened = 0 }
                    .style(.wordsAlone)
                    .alignment(horizontal: .start)
                    .isEnabled(enabled)

                Text("Opened \(opened) time\(opened == 1 ? "" : "s")")
                    .font(.size(14))

                SwitchRow("Enabled", $enabled)
            }
            .spacing(12)
        }
        """#,
        "LinksSample": #"""
        // Sources/Samples/Windows/LinksSample.swift
        /// Where this window is, and the links it was given.
        let nav: Navigation

        var body: some View {
            // Read here, so every link this window is given builds this page again.
            let given = nav.links

            return VStack {
                DebugInfoLabel()

                Link("Open the Tap sample", address: GalleryLink.sample("tap"))
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("links.tap")

                SectionTitle("Given to this window")
                if given.isEmpty {
                    Text("No link yet.")
                        .font(.size(14))
                        .textColor(Palette.subtle)
                }
                ForEach(Array(given.suffix(5).enumerated()), id: \.offset) { item in
                    Text(item.element)
                        .font(.size(14))
                }
            }
            .spacing(10)
        }
        """#,
        "LivingLayoutSample": #"""
        // Sources/Samples/Layout/LivingLayoutSample.swift
        // Each row is a number of its own, its identity; its name only says it.
        @State private var rows = [0, 1, 2]
        @State private var next = 3
        @State private var wide = false
        @State private var springy = false

        static let names = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India"]

        /// The name row `number` shows: the names in turn, counted on once they come round.
        static func name(of number: Int) -> String {
            let round = number / names.count
            return names[number % names.count] + (round == 0 ? "" : " \(round + 1)")
        }

        var body: some View {
            // NOTHING HERE SAYS "ANIMATE". Where a child sits is worked out by the
            // layout, and the host animates it from the old place to the new
            // one, so an insert slides everything under it down.
            VStack {
                // `wide` is read in THESE braces - `.columns` below asks
                // it - so widening the grid builds this closure. What the rows do
                // is counted by the reading inside their own stack.
                DebugInfoLabel()

                Text("A stack")
                    .font(.size(11))
                    .letterSpacing(1)
                    .textColor(Palette.subtle)

                let stack = VStack {
                    // INSIDE these braces, because that is where `rows` is read:
                    // Add, Remove and Shuffle build this closure, and the views
                    // left standing keep their controls.
                    DebugInfoLabel()

                    ForEach(rows) { number in
                        ZStack {
                            Text(Self.name(of: number))
                                .font(.size(15))
                                .alignment(vertical: .center)
                        }
                        .style(.card)
                        .padding(horizontal: 12, vertical: 8)
                        .background(Palette.raised)
                        .lineWidth(0)
                        .height(40)
                    }
                }
                .spacing(6)

                // A BODY FOR EVERY ROW, where asked: each comes onto its new
                // place on a spring of its own - past it, and back - in place of
                // the layout's motion.
                springy ? stack.layoutBodies(.onChange(response: .milliseconds(420), damping: 0.55)) : stack

                SwitchRow("Springy rows", $springy)
                    .accessibilityIdentifier("living.springy")

                HStack {
                    Button("Add", action: add)
                        .accessibilityIdentifier("living.add")

                    Button("Remove") { if !rows.isEmpty { rows.removeLast() } }
                        .accessibilityIdentifier("living.remove")

                    Button("Shuffle") { rows.shuffle() }
                        .accessibilityIdentifier("living.shuffle")
                }
                .spacing(8)
                .wraps(true)

                Text("A grid, its columns changing width")
                    .font(.size(11))
                    .letterSpacing(1)
                    .textColor(Palette.subtle)

                // A grid whose column widths change: every child travels to its
                // new place, because a placement is a placement whoever worked it
                // out.
                Grid {
                    cell("one", Palette.brand, at: 0)
                    cell("two", Palette.accent, at: 1)
                    cell("three", Palette.brand, at: 2, faded: true)
                }
                .columns(
                    wide ? .proportional(3) : .proportional(1),
                    .proportional(1),
                    wide ? .proportional(1) : .proportional(3))
                .columnSpacing(8)
                .height(52)

                Button("Widen the other end") { wide.toggle() }
            }
            .spacing(10)
        }

        private func add() {
            rows.insert(next, at: 0)
            next += 1
        }

        private func cell(
            _ text: String, _ color: Color, at column: Int, faded: Bool = false
        ) -> some View {
            // A frame in its color alone: a place, not a button to press.
            ZStack {
                Text(text)
                    .font(.size(13))
                    .textColor(color)
                    .alignment(horizontal: .center, vertical: .center)
            }
            .style(.card)
            .background(.transparent)
            .stroke(color)
            .lineWidth(2)
            .opacity(faded ? 0.55 : 1)
            .gridColumn(column)
        }
        """#,
        "LoadingList": #"""
        // Sources/Samples/Collections/LoadingItemsSample.swift
        @State private var first = 0
        @State private var count = 30
        @State private var visible: [Int] = []
        @State private var loading = false

        var body: some View {
            Grid {
                DebugInfoLabel()
                    .gridRow(0)

                HStack {
                    Button("Start over", action: startOver)
                        .isEnabled(first != 0 || count > 30)

                    Button("Earlier") {
                        first -= 50
                        count += 50
                    }
                    Button("Other items") { first += 1000 }

                    Text(loading ? "Loading" : "\(count) items, \(visible.count) visible")
                        .font(.size(13))
                        .textColor(Palette.accent)
                        .alignment(vertical: .center)
                }
                .spacing(12)
                .wraps(true)
                .gridRow(1)

                ItemsView(first..<first + count) { number in
                    Text("Item \(number + 1)")
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 10)
                }
                .onVisibleItemsChanged { visible = $0 }
                .preservesScrollPosition(true)
                // Within five items of the end, thirty more up to three hundred - one load at a time:
                // reaching the end again while one runs lets that go. Other items
                // swaps them for as many others, and the end asks again.
                .onEndReached(within: 5, policy: .ignoreWhileRunning) {
                    guard count < 300 else { return }

                    loading = true
                    try await Task.sleep(for: .milliseconds(400))
                    count += max(0, min(30, 300 - count))
                    loading = false
                }
                .gridRow(2)
            }
            .rows(.automatic, .automatic, .fill)
            .rowSpacing(10)
        }

        private func startOver() {
            first = 0
            count = 30
        }
        """#,
        "LocalDateTimeSample": #"""
        // Sources/Samples/DateTime/LocalDateTimeSample.swift
        // `Visit` is a package's that has never heard of an interface: `var startsAt: LocalDateTime`, `var timeZone: TimeZoneName`.
        import GalleryModels
        import StateUI

        extension SceneKey where Value == Visit {
            static let visit = SceneKey("gallery.visit")
        }

        @State(sceneKey: .visit) private var visit = Self.christmasEve

        /// Half past two in the afternoon, 15 seconds and 237 milliseconds.
        private static let christmasEve = Visit(
            startsAt: LocalDateTime(
                date: LocalDate(year: 2026, month: 12, day: 24),
                time: LocalTime(hour: 14, minute: 30, second: 15, millisecond: 237)),
            timeZone: "Europe/Warsaw")

        var body: some View {
            VStack {
                DebugInfoLabel()

                HStack {
                    DatePicker($visit.startsAt.date)
                        .accessibilityIdentifier("visit.day")
                        .accessibilityLabel("Day of the visit")

                    TimePicker($visit.startsAt.time)
                        .accessibilityIdentifier("visit.time")
                        .accessibilityLabel("Time of the visit")
                }
                .spacing(12)
                .wraps(true)
                .alignment(horizontal: .center)

                Text("\(visit.startsAt.date.text) at \(visit.startsAt.time.text), "
                    + "\(visit.startsAt.time.millisecond) ms, \(visit.timeZone)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Button("Christmas Eve") { visit = Self.christmasEve }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "LocalDropSample": #"""
        // Sources/Samples/Gestures/LocalDropSample.swift
        enum LabelName: String, CaseIterable { case red = "Red", green = "Green", blue = "Blue" }

        @State private var area = LocalDrag<LabelName>()
        @State private var labels = LabelName.allCases
        private struct Move: Equatable {
            let label: LabelName
            let destination: LabelName
        }
        @State private var target: Move?
        @State private var frames: FrameSet<LabelName>?

        var body: some View {
            VStack {
                Text("Drag a label onto another to move it there.")
                ZStack {
                    HStack {
                        ForEach(labels, id: \.self) { label in
                            ZStack { Text(label.rawValue).alignment(horizontal: .center, vertical: .center) }
                                .width(80).height(48)
                                .stroke(label == target?.destination ? Palette.accent : Palette.outline)
                                .lineWidth(2)
                                .frameKey(label)
                                .dragValue(label, in: area)
                        }
                    }
                    .spacing(0)
                }
                .width(240).height(48)
                .onFramesChanged(for: LabelName.self) { frames = $0 }
                .onLocalDrop(in: area, proposing: proposal, preview: $target, perform: move)
                Button("Restore order") { labels = LabelName.allCases }
                    .isEnabled(labels != LabelName.allCases)
            }
            .spacing(12)
        }

        private func proposal(_ drop: LocalDropUpdate<LabelName>) -> Move? {
            guard let destination = labels.first(where: { frames?.contains(drop.at, in: $0) == true }),
                  destination != drop.value, labels.contains(drop.value) else { return nil }
            return Move(label: drop.value, destination: destination)
        }

        private func move(_ action: Move) {
            guard let from = labels.firstIndex(of: action.label),
                  let place = labels.firstIndex(of: action.destination) else { return }
            var order = labels
            order.insert(order.remove(at: from), at: place)
            labels = order
        }
        """#,
        "LocalizationSample": #"""
        // Sources/Samples/Environment/Localization/LocalizationSample.swift
        @State private var localization = Localization(
            ReportCatalog.self, language: .polish, formatLocale: "pl-PL")
        @State private var count = 22.0
        private let prepared = LocalDate(year: 2026, month: 10, day: 11)
        private let recent = [
            FileItem(name: "Plan.pdf", modified: LocalDate(year: 2026, month: 9, day: 30)),
            FileItem(name: "Budżet.xlsx", modified: LocalDate(year: 2026, month: 10, day: 2)),
            FileItem(name: "Notes.txt", modified: LocalDate(year: 2026, month: 10, day: 9)),
        ]

        var body: some View {
            VStack {
                HStack {
                    Picker([nil, ReportLanguage.english, .polish], selection: localization.$language) { language in
                        language.map { $0 == .english ? "English" : "Polski" } ?? "As the system"
                    }
                    Picker([nil, LanguageTag("en-US"), "pl-PL"], selection: localization.$formatLocale) { formats in
                        formats.map { "Formats \($0)" } ?? "The system's formats"
                    }
                }
                .spacing(8)

                HStack {
                    Stepper($count)
                        .minimum(0)
                        .maximum(30)
                    Text("\(Int(count))")
                }
                .spacing(8)

                ReportView(fileCount: Int(count), recent: recent, prepared: prepared)
                    .environment(localization)

                Text("Side by side")
                    .font(.weight(.bold))
                Grid {
                    ReportView(fileCount: Int(count), recent: recent, prepared: prepared)
                        .environment(localization.speaking(.english))
                    ReportView(fileCount: Int(count), recent: recent, prepared: prepared)
                        .environment(localization.speaking(.polish))
                        .gridColumn(1)
                }
                .columns(.fill, .fill)
                .columnSpacing(16)
            }
            .spacing(14)
        }

        // Sources/Samples/Environment/Localization/ReportCatalog.swift
        /// The languages the folder report is written in.
        enum ReportLanguage: LanguageTag, CaseIterable {
            case english = "en"
            case polish = "pl"
        }

        /// The report's languages, and the one it falls back to - nothing else, so it never grows.
        enum ReportCatalog: LanguageCatalog {
            static let defaultLanguage = ReportLanguage.english
        }

        // Sources/Samples/Environment/Localization/ReportEnglish.swift
        extension ReportResources {
            static let english = ReportResources(
                heading: "Folder report",
                prepared: Message { day, context in
                    "Prepared on \(context.date(day, format: .long))"
                },
                fileCount: Message { count, context in
                    let number = context.number(count)
                    return context.plural(count,
                        one: "The folder holds \(number) file.",
                        other: "The folder holds \(number) files.")
                },
                recent: "Recently changed",
                footer: "Generated by Files",
                headingMetrics: TextMetrics(size: 20, lineHeight: 1.15))
        }

        // Sources/Samples/Environment/Localization/ReportPolish.swift
        extension ReportResources {
            static let polish = ReportResources(
                heading: "Raport folderu",
                prepared: Message { day, context in
                    "Sporządzono \(context.date(day, format: .long))"
                },
                fileCount: Message { count, context in
                    let number = context.number(count)
                    return context.plural(count,
                        one: "Folder zawiera \(number) plik.",
                        few: "Folder zawiera \(number) pliki.",
                        many: "Folder zawiera \(number) plików.",
                        other: "Folder zawiera \(number) pliku.")
                },
                recent: "Ostatnio zmienione",
                footer: "Wygenerowano w aplikacji Pliki",
                headingMetrics: TextMetrics(size: 20, lineHeight: 1.15))
        }

        // Sources/Samples/Environment/Localization/ReportResources.swift
        /// A base typeface: its size and its line height. The user's text size still scales it.
        struct TextMetrics {
            let size: Double
            let lineHeight: Double
        }

        /// What the folder report says - the document's own words, a part of its own.
        struct ReportResources: LocalizedResources {
            typealias Catalog = ReportCatalog

            let heading: String
            let prepared: Message<LocalDate>
            let fileCount: Message<Int>
            let recent: String
            let footer: String
            let headingMetrics: TextMetrics

            static func resources(for language: ReportLanguage) -> ReportResources {
                switch language {
                case .english: .english
                case .polish: .polish
                }
            }
        }

        // Sources/Samples/Environment/Localization/ReportView.swift
        /// A file the folder holds: data, so it reads the same in every language.
        struct FileItem: Hashable {
            let name: String
            let modified: LocalDate
        }

        /// The document: every word, plural form and date in it follows the nearest localization.
        struct ReportView: View {
            @Environment private var res: ReportResources
            @Environment private var localization: Localization<ReportCatalog>
            let fileCount: Int
            let recent: [FileItem]
            let prepared: LocalDate

            var body: some View {
                VStack {
                    Text(res.heading)
                        .font(.size(res.headingMetrics.size))
                        .lineHeight(res.headingMetrics.lineHeight)
                        .font(.weight(.bold))
                    Text(localization.text(res.prepared, prepared))
                    Text(localization.text(res.fileCount, fileCount))

                    Text(res.recent)
                        .font(.weight(.bold))
                    ForEach(recent) { file in
                        VStack {
                            Text(file.name)
                            Text(localization.date(file.modified, format: .medium))
                                .textColor(Palette.subtle)
                        }
                    }

                    Text(res.footer)
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(6)
            }
        }
        """#,
        "LongList": #"""
        // Sources/Samples/Collections/ItemsViewSample.swift
        @State private var numbers = Array(0..<1_000)
        @State private var selectedRowID: Int?
        @State private var openedRowID: Int?

        var body: some View {
            Grid {
                // Every row one place down, or one place up: the list moves each
                // row it shows, and the selection goes with its row.
                HStack {
                    Button("Rotate +1") { numbers.insert(numbers.removeLast(), at: 0) }

                    Button("Rotate −1") { numbers.append(numbers.removeFirst()) }
                }
                .spacing(10)
                .alignment(horizontal: .center)
                .gridRow(0)

                // One view per item, the item its identity - built as the
                // platform's own list comes near it, never all at once.
                ItemsView(numbers) { number in
                    HStack {
                        Text("\(number)")
                            .font(.size(14))
                            .width(90)
                            .alignment(vertical: .center)

                        Text("\(number * number)")
                            .font(.size(13))
                            .textColor(Palette.subtle)
                            .alignment(vertical: .center)
                    }
                    .spacing(12)
                    .padding(horizontal: 14, vertical: 10)
                }
                .header {
                    Text("N and N², a thousand times")
                        .font(.size(11).weight(.bold))
                        .textColor(Palette.subtle)
                        .padding(horizontal: 14, vertical: 8)
                        .background(Palette.raised)
                }
                .footer {
                    Text("That is all of them.")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                        .padding(horizontal: 14, vertical: 8)
                }
                .selection($selectedRowID)
                // A tap or a click opens a row; on a keyboard, Return opens the selected one.
                .onItemActivated { openedRowID = $0 }
                .gridRow(1)

                // Built again only for the selection and the row opened: scrolling
                // builds rows, never the page.
                DebugInfoLabel()
                    .gridRow(3)

                Text((selectedRowID.map { "Row \($0) is selected." } ?? "Tap a row.")
                    + (openedRowID.map { " Row \($0) opened." } ?? ""))
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .gridRow(2)
            }
            .rows(.automatic, .fill, .automatic, .automatic)
            .rowSpacing(10)
        }
        """#,
        "LongPressSample": #"""
        // Sources/Samples/Gestures/LongPressSample.swift
        @State private var taps = 0
        @State private var presses = 0
        @State private var longer = 0

        var body: some View {
            VStack {
                // The counts are read here, so every tap and long press builds this closure.
                DebugInfoLabel()

                ZStack {
                    Text("Tap or long press this box")
                        .font(.size(15))
                        .padding(24)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .onTapped { taps += 1 }
                .onLongPressed { presses += 1 }

                ZStack {
                    Text("Press this one for a second")
                        .font(.size(15))
                        .padding(24)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .onLongPressed(minimum: .seconds(1)) { longer += 1 }

                Text("Tapped \(taps), long pressed \(presses), for a second \(longer)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "MailFilters": #"""
        // Sources/Samples/Navigation/PopoverSample.swift
        @State private var filtering = false
        @State private var unreadOnly = false
        @State private var flaggedOnly = false

        var body: some View {
            VStack {
                Button("Filters") { filtering = true }
                    .alignment(horizontal: .start)
                    .popover(isPresented: $filtering) {
                        VStack {
                            Toggle("Unread only", isOn: $unreadOnly).kind(.switch)
                            Toggle("Flagged only", isOn: $flaggedOnly).kind(.switch)
                            Button("Done") { filtering = false }
                        }
                        .spacing(12)
                        .padding(16)
                    }

                Text(filtering ? "The popover shows" : "The popover is closed")
                    .font(.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(10)
            .alignment(horizontal: .start)
        }
        """#,
        "MailList": #"""
        // Sources/Samples/Collections/ItemActionsSample.swift
        @State private var mail = ["Lunch on Friday?", "Your order shipped", "Weekly notes", "Old news"]
        @State private var archived = 0

        var body: some View {
            Grid {
                Text("\(archived) archived")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .gridRow(0)

                ItemsView(mail) { message in
                    Text(message)
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 12)
                        // The item's actions, written once: a swipe where the platform swipes a list's items.
                        .contextMenu {
                            Button("Archive") {
                                mail.removeAll { $0 == message }
                                archived += 1
                            }
                            Button("Delete") { mail.removeAll { $0 == message } }.role(.destructive)
                        }
                }
                .gridRow(1)
            }
            .rows(.automatic, .fill)
            .rowSpacing(10)
        }
        """#,
        "MainPage.bar": #"""
        // Sources/Gallery/MainPage.swift
        // The gallery's own actions, declared once over every page of the
        // detail - the part a sidebar view's own stand in unless they say
        // another - together on one background: a page's own stand nearer
        // the title, and these keep their place at the edge. Each wears an
        // icon, which keeps its size on the bar steady; its caption stays
        // for accessibility and for bars that show words.
        .toolbar {
            ToolbarGroup {
                Button {
                    window.toggleDebugInspector()
                } label: {
                    Label("Inspector", icon: .info)
                }
                .id("stateui.inspector")
                .accessibilityIdentifier("stateui.inspector")

                if !nav.showing(.home) {
                    Button.home(nav)
                }
            }

            // The menu's own: over the sidebar, and at the detail's start
            // while the sidebar is hidden.
            if bar.showsSurprise {
                Button {
                    nav.surprise(from: catalog, on: device)
                } label: {
                    Label("Surprise me", icon: "nav_surprise.png")
                }
                    .placement(.sidebar)
            }
        }
        """#,
        "MainPage.closing": #"""
        // Sources/Gallery/MainPage.swift
        // Asked before the window closes - by its close button, the system's
        // Back, or a program's close: its user decides while the switch is on.
        .onWindowCloseRequested {
            guard nav.asksBeforeClosing else { return true }
            return try await window.confirm("Close this window?", accept: "Close", cancel: "Keep open")
        }
        """#,
        "MainPage.created": #"""
        // Sources/Gallery/MainPage.swift
        // The window's name and its size: `width` and `height` are its size
        // as it opens, the minimum how small the user may drag it before the
        // layout stops making sense - and no maximum, so maximized it fills
        // the largest screen. On a phone or a
        // tablet the system sizes the window and these go unused - and the
        // gallery writes no `x` or `y` on purpose: pinning an app to the same
        // corner of the screen at every launch is worse than letting the
        // platform place it.
        .onCreated {
            window.title = "StateUI Gallery"
            window.width = 1100
            window.height = 800
            dress(window)
            window.minimumWidth = 700
            window.minimumHeight = 500
            window.isMaximizable = true
            window.isMinimizable = true

            log.note("created")
        }
        // The Appearance sample changes the look while the window stands.
        .onChanged(appearance.look(dark: false)) { dress(window) }
        .onChanged(appearance.look(dark: true)) { dress(window) }
        .onChanged(application.info.accentColor) { dress(window) }
        """#,
        "MainPage.detail": #"""
        // Sources/Gallery/MainPage.swift
        /// The other half of the sidebar view: the section, arranged the way that section
        /// wants to be.
        ///
        /// Almost always a STACK - a `NavigationStack` over the path, with the
        /// section's own page underneath. The tabs demonstration is the exception,
        /// and it is the reason this is a function rather than one expression: a
        /// `TabView` is a page like any other, so a section may simply be one -
        /// and a stack may sit inside one of its tabs.
        @ViewBuilder
        func detail() -> some View {
            if case .tabs = nav.section {
                tabs()
            } else {
                NavigationStack(nav.$path) {
                    root()
                } destination: { route in
                    page(for: route, path: nav.$path)
                }
            }
        }
        """#,
        "MainPage.links": #"""
        // Sources/Gallery/MainPage.swift
        // A link the application is asked to open, given to this window: the
        // window shows the sample it names - its own navigation, as every
        // gallery window moves on its own.
        .onLinkOpened(policy: .waitForPrevious) { address in
            nav.follow(link: address, in: catalog)
        }
        """#,
        "MainPage.look": #"""
        // Sources/Gallery/MainPage.swift
        .barItemLook(appearance.barItemLook)
        .barItemLook(appearance.footHasItsOwnLook ? appearance.footItemLook : appearance.barItemLook, at: .bottom)
        .barGroupSpacing(appearance.$footGroupSpacing, at: .bottom)

        /// What a surface of the gallery is made of, a material for each theme as
        /// its looks say - the platform's own in a theme whose look leaves it.
        private func surface(_ part: KeyPath<ThemeLook, SurfaceLook>, _ painted: GallerySurface) -> Material {
            let system = application.info.accentColor
            return Material(
                light: appearance.look(dark: false)[keyPath: part].material(system: system, for: painted),
                dark: appearance.look(dark: true)[keyPath: part].material(system: system, for: painted))
        }

        /// Dresses `window` as the gallery's looks say, one for each theme: what it
        /// is made of behind its pages - the platform's own where both leave it.
        private func dress(_ window: WindowSession) {
            let unsaid = appearance.look(dark: false).window.material == .platform
                && appearance.look(dark: true).window.material == .platform
            window.background = unsaid ? nil : surface(\.window, .window)
        }
        """#,
        "MainPage.modal": #"""
        // Sources/Gallery/MainPage.swift
        // What is over all of it: a page presented over the sidebar view,
        // the stack and the bars alike - while the state says so, the
        // user's dismissal writing it false.
        .sheet(isPresented: nav.$presentsPage) {
            ModalPage(shown: nav.$presentsPage, depth: 1)
        }
        """#,
        "MainPage.overlays": #"""
        // Sources/Gallery/MainPage.swift
        // The window's notice, over every page while the gallery says so.
        .overlays {
            if nav.windowNotice {
                WindowNotice(words: "Over every page", shown: nav.$windowNotice)
            }
        }
        """#,
        "MainPage.split": #"""
        // Sources/Gallery/MainPage.swift
        SidebarView {
            MenuPage(
                catalog: catalog,
                nav: nav,
                log: log,
                listsHiddenRow: nav.listsHiddenRow)
        } detail: {
            detail()
        }
        .showsSidebar(nav.$menuOpen)
        // What the sidebar stands on beside the page and sliding over it,
        // in each theme, as the gallery's looks say.
        .sidebarBackground(surface(\.sidebar, .sidebar))
        .sidebarOverlayBackground(surface(\.sidebarOverlay, .sidebarOverlay))
        // Where the platform places it for the room: a choice closes it
        // over the page and leaves it open beside it.
        .sidebarOverlays(into: nav.$menuOverlays)
        // Whether the bar offers the menu's button - the Sidebar view
        // sample's switch takes it away.
        .showsSidebarToggle(nav.$showsMenuButton)
        """#,
        "MainPage.tabs": #"""
        // Sources/Gallery/MainPage.swift
        /// The one section that is not a stack: a `TabView` over a list of the
        /// author's own enum, with a stack inside its `.stack` tab.
        func tabs() -> some View {
            TabView(nav.tabs) { which in
                switch which {
                case .stack:
                    NavigationStack(nav.$tabsPath) {
                        TabsPage(nav: nav, path: nav.$tabsPath)
                    } destination: { route in
                        page(for: route, path: nav.$tabsPath)
                    }
                    // A tab's caption and picture are what its page says, and this
                    // tab's page is the stack rather than the page inside it - so
                    // they are written on the stack.
                    .pageTitle("Stack")
                    .pageIcon("tab_bar.png")

                case .second:
                    SecondTabPage(nav: nav)

                case .extra(let number):
                    TabsExtraPage(nav: nav, number: number)
                }
            }
            .selection(nav.$tab)
        }
        """#,
        "MapSample": #"""
        // Sources/Samples/Media/MapSample.swift
        @State private var said = "Tap the map or a pin"

        @State private var map = Control<Map>()
        @State private var imagery = MapImagery.standard
        @State private var traffic = false
        @State private var showsMe = false
        @State private var locked = false

        /// The places the map marks.
        private static let places = [
            Place(name: "Wawel Castle", address: "Wawel 5", role: .place, latitude: 50.0540, longitude: 19.9354),
            Place(name: "Main Market Square", address: "Main Market Square 1/3", role: .searchResult,
                  latitude: 50.0617, longitude: 19.9373),
        ]

        /// A place on the map: its name, where it stands, and what it is.
        private struct Place {
            let name: String
            let address: String
            let role: MapMarkerRole
            let latitude: Double
            let longitude: Double
        }

        var body: some View {
            #if WEB && !WEBMAP
            // Google's map is a script from Google's site, run in the page; the
            // page the Gallery publishes runs none, so its place says what brings it.
            Text("The map appears here once a developer connects a Google Maps key.")
                .font(.size(13))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)
                .padding(24)
                .background(Palette.well)
            #else
            // The opening region is the INITIALIZER's, not an `.onCreated` act:
            // written here it is kept until the platform's map has connected,
            // while an act can land an instant too early and be overwritten
            // by the map's own opening view.
            let city = Map(region: MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
                .control(map)
                // What the map draws, and whether the user may move it.
                .imagery(imagery)
                .showsTraffic(traffic)
                .showsUserLocation(showsMe)
                .isZoomEnabled(!locked)
                .isScrollEnabled(!locked)
                .markers {
                    // Each place its own marker by its name, so a place put
                    // before the others leaves them themselves.
                    Self.places.map { place in
                        MapMarker(place.name, at: MapLocation(latitude: place.latitude, longitude: place.longitude))
                            .id(place.name)
                            .subtitle(place.address)
                            // What the marker stands for, which is what decides
                            // the icon the platform draws for it.
                            .role(place.role)
                            .onSelected { said = "marker: \(place.name)" }
                            .onDetailsClicked { said = "details: \(place.name)" }
                    }
                }
                .onLocationClicked { location in
                    said = "map: \(rounded(location.latitude)), \(rounded(location.longitude))"
                }

            GeometryReader { geometry in
                let beside = geometry.size.height < 360 && geometry.size.width > 280
                Grid {
                    if beside {
                        ScrollView { options(stacked: true) }
                    } else {
                        options(stacked: false)
                    }

                    Grid {
                        city
                        Text(said)
                            .font(.monospaced.size(12))
                            .textColor(Palette.accent)
                            .gridRow(1)
                    }
                    .rows(.fill, .automatic)
                    .rowSpacing(8)
                    .gridColumn(beside ? 1 : 0)
                    .gridRow(beside ? 0 : 1)
                }
                .columns(beside ? [.fixed(132), .fill] : [.fill])
                .rows(beside ? [.fill] : [.automatic, .fill])
                .rowSpacing(12)
                .columnSpacing(12)
            }
            #endif
        }

        #if !WEB || WEBMAP
        private func options(stacked: Bool) -> some View {
            VStack {
                DebugInfoLabel()

                Stack(stacked ? .vertical : .horizontal) {
                    Button("Old Town", policy: .cancelPrevious) {
                        try await map.show(
                            MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
                    }

                    Button("Poland", policy: .cancelPrevious) {
                        try await map.show(
                            MapRegion(center: MapLocation(latitude: 52.1, longitude: 19.4), radiusMeters: 350_000))
                    }

                    // What it DRAWS, cycled so all three can be seen.
                    Button(imagery == .standard ? "Street" : imagery == .satellite ? "Satellite" : "Hybrid") {
                        imagery =
                            imagery == .standard
                            ? .satellite
                            : imagery == .satellite ? .hybrid : .standard
                    }
                }
                .spacing(8)
                .alignment(horizontal: .center)

                Stack(stacked ? .vertical : .horizontal) {
                    SwitchRow("Traffic", $traffic)

                    SwitchRow("Show me", $showsMe)
                }
                .spacing(16)
                .alignment(horizontal: .center)

                // Zoom and drag both off at once, which is what "locked" means to
                // a user.
                SwitchRow("Locked", $locked)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        #endif

        /// Four decimal places - about eleven meters - so a tapped point reads as
        /// a coordinate rather than a river of digits.
        private func rounded(_ degrees: Double) -> Double {
            (degrees * 10_000).rounded() / 10_000
        }
        """#,
        "MaterialsSample": #"""
        // Sources/Samples/Styles/MaterialsSample.swift
        /// Which of the blurs the blurred panel wears.
        @State private var thickness = Blur.regular

        /// Whether the blur wears the gallery's color as a tint.
        @State private var tinted = false

        /// Whether the glass is the clearer kind.
        @State private var clear = false

        /// Whether the glass answers the touch and the pointer.
        @State private var interactive = false

        /// The color the last panel animates to and back - a color's channel.
        @State private var wash = Palette.accent

        /// Which ground the last panel stands on: a blur, a color, or none.
        @State private var ground = 0

        /// The blurs on offer, thinnest first.
        private static let blurs: [(name: String, blur: Blur)] = [
            ("Ultra thin", .ultraThin), ("Thin", .thin), ("Regular", .regular), ("Thick", .thick),
            ("Ultra thick", .ultraThick),
        ]

        var body: some View {
            let blur = tinted ? thickness.tint(Palette.accent.opacity(0.25)) : thickness
            let glass = (clear ? Glass.clear : .regular).isInteractive(interactive)

            return VStack {
                ZStack {
                    // Stripes of color behind the panels: what each lets through shows on them.
                    Grid {
                        Surface(.tomato)
                            .gridColumn(0)
                        Surface(.gold)
                            .gridColumn(1)
                        Surface(.steelBlue)
                            .gridColumn(2)
                        Surface(.white)
                            .gridColumn(3)
                        Surface(Palette.accent)
                            .gridColumn(4)
                    }
                    .columns(.fill, .fill, .fill, .fill, .fill)

                    Grid {
                        panel("Color", .color(Palette.accent), on: Palette.onAccent).gridRow(0).gridColumn(0)
                        panel("Gradient", .gradient(Palette.identity), on: Palette.onAccent).gridRow(0).gridColumn(1)
                        panel("Blur", .blur(blur)).gridRow(1).gridColumn(0)
                        panel("Glass", .glass(glass)).gridRow(1).gridColumn(1)
                        // A blur in the dark theme, and nearly white in the light one.
                        panel("Light and dark", Material(light: .color(Color.white.opacity(0.85)), dark: .blur(.regular)))
                            .gridRow(2).gridColumn(0)
                        // A color's channel: the host animates the color, and no view is built again.
                        words("A color's channel", on: Palette.onAccent)
                            .background($wash)
                            .shape(.roundedRectangle(14))
                            .height(76)
                            .gridRow(2).gridColumn(1)
                        // One panel whose ground changes kind: a blur gives way to a color, and that to none.
                        panel(["Blur", "Color", "None"][ground], [.blur(blur), .color(Palette.accent), .color(.transparent)][ground],
                              on: ground == 1 ? Palette.onAccent : Palette.text)
                            .gridRow(3).gridColumn(0)
                    }
                    .columns(.fill, .fill)
                    .rowSpacing(12)
                    .columnSpacing(12)
                    .padding(16)
                }
                .shape(.roundedRectangle(14))
                .clipsContent(true)

                Picker(Self.blurs.map(\.blur), selection: $thickness) { blur in
                    Self.blurs.first { $0.blur == blur }?.name ?? ""
                }
                    .accessibilityIdentifier("materials.thickness")
                    .accessibilityLabel("Blur")
                SwitchRow("Tinted blur", $tinted)
                SwitchRow("Clear glass", $clear)
                SwitchRow("Glass answers the touch", $interactive)
                Button("Change the color") { wash = wash == Palette.accent ? Palette.brand : Palette.accent }
                    .alignment(horizontal: .center)
                Button("Blur, color, none") { ground = (ground + 1) % 3 }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("materials.ground")
            }
            .spacing(10)
        }

        /// A panel of `material`, named in a color that reads on it.
        private func panel(_ name: String, _ material: Material, on color: Color = Palette.text) -> ZStack {
            words(name, on: color)
                .background(material)
                .shape(.roundedRectangle(14))
                .height(76)
        }

        /// A panel's name, in its middle.
        private func words(_ name: String, on color: Color) -> ZStack {
            ZStack {
                Text(name)
                    .font(.size(13).weight(.bold))
                    .textColor(color)
                    .alignment(horizontal: .center, vertical: .center)
            }
        }
        """#,
        "MenuBarSample": #"""
        // Sources/Samples/Navigation/MenuBarSample.swift
        @State private var saved = 0
        @State private var exported = 0

        /// Whether this page saves: its File menu then holds Save.
        @State private var pageSaves = false

        /// Whether this page adds a menu of its own.
        @State private var ownMenu = false

        /// Where new documents are kept, chosen in File.
        @State private var place = "Home"

        /// Whether documents stay at home: a choice of another place is taken back.
        @State private var pinned = false

        /// Words to edit through the Edit menu's own entries.
        @State private var note = "Edit me"

        var body: some View {
            VStack {
                // The counts are read here, so every entry that acts builds
                // this closure.
                DebugInfoLabel()

                Text("Saved \(saved) time(s), exported \(exported), kept in \(place)")
                    .font(.size(17))

                Text("Open File from the menu bar, More on iPhone, Android and Web, or the main menu on GNOME.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                switchRow($pageSaves, "This page saves", id: "menubar.pageSaves")
                switchRow($ownMenu, "A menu of its own", id: "menubar.ownMenu")
                switchRow($pinned, "Keep documents at home", id: "menubar.pinned")

                Text("Type here, then choose Clear from Edit.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                TextField($note)
                    .accessibilityIdentifier("menubar.note")
                    .accessibilityLabel("Words to edit")
            }
            .spacing(12)
            // File, joined by its identity with the platform's own where it has
            // one: this page's entries are a section of their own.
            .menuBar {
                Menu("File") {
                    if pageSaves {
                        Button {
                            saved += 1
                        } label: {
                            Label("Save", icon: .save)
                        }
                        .id("save")
                    }

                    Button("Export…") { exported += 1 }
                        .id("export")

                    // A choice standing in the menu under the words heading its
                    // section: its options checked as one.
                    Text("Keep documents in")
                    Picker(["Home", "Work", "Travel"], selection: $place)
                        .onSelectionChanged { if pinned { place = "Home" } }
                        .id("place")
                }
                .joins(.file)

                // Edit holds the platform's own entries, acting on the field the
                // user typed into; Clear stands after them, this page's own.
                Menu("Edit") {
                    Button("Clear") { note = "" }
                        .id("clear")
                }
                .joins(.edit)

                // A link: the command opening its address in the browser.
                Menu("Help") {
                    Link("StateUI on the Web", address: "https://stateui.dev")
                        .id("web")
                }
                .joins(.help)

                if ownMenu {
                    Menu("Sample") {
                        Button("Save twice") { saved += 2 }
                    }
                    .id("sample")
                }
            }
        }

        /// A switch and what it says, told apart for scripts by `id`.
        private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
            Toggle(words, isOn: value).kind(.switch)
                .accessibilityIdentifier(id)
        }
        """#,
        "MenuPage": #"""
        // Sources/Gallery/MenuPage.swift
        /// The gallery's sidebar - and it is an ordinary page.
        ///
        /// Each row writes the navigation state when tapped. The version and
        /// device details share a bottom toolbar.
        ///
        /// Its title and picture name the gallery where the platform's chrome names
        /// an application over the sidebar.
        struct MenuPage: View {
            /// The gallery's mark beside its name: none on Windows, where a mark on the
            /// title bar reads as a button; the violet one on Android's sidebar bar,
            /// which stands on the theme's light or dark ground.
            private static var mark: ImageSource {
                #if WINUI
                ""
                #elseif ANDROID
                "stateui_mark_violet.png"
                #else
                "stateui_mark.png"
                #endif
            }


            /// Everything the gallery shows - the rows are one per group.
            let catalog: Catalog

            /// Where the gallery is, so a row can move it and know whether it is the
            /// row the user is on.
            let nav: Navigation

            /// What the window has said about its life - written by the
            /// `WindowPhaseLog` this page holds, as the window's phase moves.
            let log: WindowLog

            /// Whether the row that is hidden by default is listed - the Sidebar view sample
            /// writes it, and here it is an `if` around the row.
            let listsHiddenRow: Bool

            /// The device's facts: which samples Surprise me draws from, and the line
            /// at the bottom.
            @Environment(\.device) private var device

            /// The StateUI release the line at the bottom names.
            @Environment(\.application) private var application

            var body: some View {
                ScrollView {
                    ZStack {
                        rows
                        WindowPhaseLog(log: log)
                    }
                }
                .ignoresSafeArea(.all)
                // Both columns use the platform's bottom bar and its safe area.
                .toolbar(.bottom) {
                    Text("StateUI \(application.info.libraryVersion)")
                        .placement(at: .start)
                        .hidesWithSidebar(true)
                    Text("\(device.info.platform) \(device.info.architecture) · \(device.info.formFactor)")
                        .hidesWithSidebar(true)
                }
                .pageTitle("StateUI")
                .pageIcon(Self.mark)
            }

            /// Home, one row per group, the row that is not always listed, and the one
            /// row that goes nowhere fixed: it opens a sample chosen at random.
            private var rows: some View {
                VStack {
                    MenuRow("Home") { nav.open(.home) }
                        .icon("nav_home.png")
                        .current(nav.showing(.home))

                    // One row per group, built from the catalog - so a new group is a
                    // line there rather than a change here.
                    ForEach(catalog.groups, id: \.route) { group in
                        MenuRow(group.title) { nav.openGroup(group.route) }
                            .icon(group.icon)
                            .current(nav.showingGroup(group.route))
                    }

                    // A row the menu lists only when it is told to. The page behind it
                    // is reachable either way - `.hidden` is a value, and a value nobody
                    // drew a row for is still a value. The list being a view, the answer
                    // is an `if`.
                    if listsHiddenRow {
                        MenuRow("Not in the list") { nav.open(.hidden) }
                            .icon("nav_hidden.png")
                            .current(nav.showing(.hidden))
                    }

                    // A row with no fixed place to go: it pushes a sample chosen at
                    // random. It needs no type of its own: the same view, with a
                    // different handler.
                    MenuRow("Surprise me") { nav.surprise(from: catalog, on: device) }
                        .icon("nav_surprise.png")
                }
                // Clear of the pane's edges, so the current row's fill stands inside it.
                .padding(horizontal: 10, vertical: 8)
            }
        }
        """#,
        "ModalPage": #"""
        // Sources/Samples/Navigation/ModalPage.swift
        /// A page presented OVER everything - the bars, the menu and the stack alike.
        ///
        /// A sheet has no bar of its own, so it carries its own way out; a stack
        /// presented in a sheet brings its bar. Each sheet stands on the button
        /// presenting it, by a state of its own.
        struct ModalPage: View {
            /// Whether this page stands presented: Close writes it false.
            @Binding var shown: Bool

            /// How many sheets stand, this one included.
            let depth: Int

            /// Whether another page stands over this one, and whether a stack does.
            @State private var presentsAnother = false
            @State private var presentsStack = false

            /// What the field says, and which of the two words the arrows mark.
            @State private var query = ""
            @State private var mark = 0

            var body: some View {
                VStack {
                    SectionTitle("Over everything")

                    Text("Native modal page")
                        .font(.size(20).weight(.bold))
                        .textAlignment(horizontal: .center)

                    Text("Present a stack: its bar comes with it.")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)

                    // The field holds the keyboard in the sheet and takes the arrows itself.
                    VStack {
                        TextField($query)
                            .placeholder("Type here: Up and Down move the mark")
                            .isTextPredictionEnabled(false)
                            .onKeyPressed([.upArrow, .downArrow]) { press in mark = press.key == .upArrow ? 0 : 1 }

                        Text(mark == 0 ? "▸ One    Two" : "One    ▸ Two")
                            .font(.size(13))
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(6)

                    Button("Close") { shown = false }
                        .alignment(horizontal: .center)

                    Button("Present another") { presentsAnother = true }
                        .alignment(horizontal: .center)
                        .sheet(isPresented: $presentsAnother) {
                            ModalPage(shown: $presentsAnother, depth: depth + 1)
                        }

                    Button("Present a stack") { presentsStack = true }
                        .alignment(horizontal: .center)
                        .sheet(isPresented: $presentsStack) {
                            StackSheet(shown: $presentsStack)
                        }

                    Text("Depth: \(depth)")
                        .font(.monospaced.size(12))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(16)
                .padding(24)
                .alignment(vertical: .center)
            }
        }

        /// A stack presented in a sheet: the bar over its pages is the stack's own, its close button the page's to offer.
        struct StackSheet: View {
            @Binding var shown: Bool
            @State private var path: [Int] = []
            @State private var offersClose = true

            var body: some View {
                NavigationStack($path) {
                    VStack {
                        Toggle("Close button", isOn: $offersClose).kind(.switch)
                        Button("Push") { path.append(path.count + 1) }
                        Button("Close") { shown = false }
                    }
                    .spacing(16)
                    .padding(24)
                    .galleryPage("In a stack")
                    .showsCloseButton(offersClose)
                } destination: { number in
                    Text("Page \(number)")
                        .padding(24)
                        .galleryPage("Pushed")
                }
            }
        }
        """#,
        "ModalSample": #"""
        // Sources/Samples/Navigation/ModalSample.swift
        let nav: Navigation

        var body: some View {
            VStack {
                DebugInfoLabel()

                Button("Present native modal") { nav.presentsPage = true }
                    .accessibilityIdentifier("modal.present")
                    .alignment(horizontal: .center)

                Text(nav.presentsPage ? "Presented" : "Nothing presented")
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }
        """#,
        "MomentPickersSample": #"""
        // Sources/Samples/DateTime/MomentPickersSample.swift
        // `Date`'s own module, without the calendars and languages a Web module would carry with it.
        #if canImport(FoundationEssentials)
        import FoundationEssentials
        #else
        import Foundation
        #endif
        // `Appointment` is a package's that has never heard of an interface: `var startsAt: Date`.
        import GalleryModels
        import StateUI

        @Environment(\.locale) private var locale
        // 1 June 2026, 07:15:42.237 in UTC.
        @State private var appointment = Appointment(startsAt: Date(timeIntervalSince1970: 1_780_298_142.237))
        @State private var said = "Nothing picked yet"

        var body: some View {
            VStack {
                DebugInfoLabel()

                HStack {
                    DatePicker($appointment.startsAt)
                        .format(.long)
                        .accessibilityIdentifier("moment.day")
                        .accessibilityLabel("Day")
                        .onDateChanged { said = "Day picked: \($0.text)" }

                    TimePicker($appointment.startsAt)
                        .accessibilityIdentifier("moment.time")
                        .accessibilityLabel("Time")
                        .onTimeChanged { said = "Time picked: \($0.text)" }
                }
                .spacing(12)
                .wraps(true)
                .alignment(horizontal: .center)

                // The moment itself, to the millisecond: what no picker shows stands as it stood.
                Text("\((appointment.startsAt.timeIntervalSince1970 * 1_000).rounded() / 1_000) seconds since 1970")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Text("\(said), in \(locale.timeZone?.identifier ?? "the device's zone")")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                HStack {
                    Button("An hour later") { appointment.startsAt.addTimeInterval(3_600) }

                    Button("A week later") { appointment.startsAt.addTimeInterval(7 * 86_400) }
                }
                .spacing(10)
                .wraps(true)
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "MotionLawSample": #"""
        // Sources/Samples/Animation/MotionLawSample.swift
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
        """#,
        "MovingEditorSample": #"""
        // Sources/Samples/Layout/MovingEditorSample.swift
        @State private var left = true
        @State private var draft = "Select a word and move the editor."
        @State private var opened = false
        @State private var path: [Int] = []

        var body: some View {
            VStack {
                HStack {
                    Button("Move editor") { left.toggle() }
                        .accessibilityIdentifier("movingEditor.move")
                    Button("Open as a page") { opened = true }
                        .accessibilityIdentifier("movingEditor.open")
                }
                .spacing(12)
                .wraps(true)
                panels("movingEditor")
                    .identityScope(keeping: ["draft"])
                    .height(180)
            }
            .spacing(12)
            .sheet(isPresented: $opened) {
                NavigationStack($path) {
                    panels("movingEditor.page")
                        .pageTitle(left ? "Editing the original" : "Editing the review")
                        .identityScope(keeping: ["draft"])
                        .safeAreaInset(edge: .bottom) {
                            Button("Move editor") { left.toggle() }
                                .accessibilityIdentifier("movingEditor.page.move")
                        }
                } destination: { _ in
                    Text("")
                }
            }
        }

        private func panels(_ name: String) -> some View {
            SplitView(.horizontal) {
                VStack {
                    Text("Original")
                    if left { editor(name).id("draft") }
                }
                VStack {
                    Text("Review")
                    if !left { editor(name).id("draft") }
                }
            }
        }

        private func editor(_ name: String) -> some View {
            TextEditor($draft)
                .height(120)
                .accessibilityIdentifier("\(name).draft")
        }
        """#,
        "MultiWindowSample": #"""
        // Sources/Samples/Windows/MultiWindowSample.swift
        /// The look every gallery window wears, which the Fonts and Colors
        /// windows change.
        let appearance: SessionAppearance

        /// The galleries' scene as it runs: its windows, and closing it whole.
        @Environment(\.scene) private var scene

        /// The application as it runs - which opens a window in the scene
        /// declaring it.
        @Environment(\.application) private var application

        /// What the last button answered: the window it opened or closed, or what
        /// it was refused with.
        @State private var said = "Nothing asked yet."

        var body: some View {
            VStack {
                preview

                SectionTitle("The scene's windows")

                HStack {
                    opens("Fonts", .fonts)
                    opens("Colors", .colors)
                }
                .spacing(10)
                .alignment(horizontal: .center)

                HStack {
                    closes("Close fonts", .fonts)
                    closes("Close colors", .colors)
                }
                .spacing(10)
                .alignment(horizontal: .center)

                VStack {
                    DebugInfoLabel()

                    Text(said)
                        .font(.monospaced.size(13))
                        .textColor(Palette.accent)
                        .textAlignment(horizontal: .center)

                    Text("Windows in this scene: \(scene.windows.count)")
                        .font(.size(13))
                        .textAlignment(horizontal: .center)

                    Text(scene.windows.map { $0.title ?? "untitled" }.joined(separator: " · "))
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(4)

                SwitchRow("Hide them behind another scene", appearance.$hidesTools)
                SwitchRow("Keep them on top", appearance.$floatsTools)

                SectionTitle("A window per value")

                HStack {
                    swatch(1)
                    swatch(2)
                    swatch(3)
                }
                .spacing(10)
                .alignment(horizontal: .center)

                Button("Close swatch 2", policy: .ignoreWhileRunning) { await closeSwatch(2) }
                    .alignment(horizontal: .center)

                SectionTitle("More gallery windows")

                Button("New gallery window", policy: .ignoreWhileRunning) { await openAnother() }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("scene.open")

                Button("Close every gallery window", policy: .ignoreWhileRunning) { await closeThis() }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("scene.close")
            }
            .spacing(12)
        }

        /// A line in the scene's font, on its color - what its two windows change.
        private var preview: some View {
            let worn = appearance.look(dark: application.info.theme == .dark).bars.color

            return Text("The quick brown fox jumps over the lazy dog.")
                .font(.family(appearance.font.isEmpty ? .system : "\(appearance.font)").size(20))
                .textColor(worn.carriesThemesWords ? Palette.text : .white)
                .textAlignment(horizontal: .center)
                .padding(12)
                .background(worn.color(system: application.info.accentColor, for: .bar))
        }

        /// The button that opens one of the scene's windows.
        private func opens(_ caption: String, _ kind: WindowKind<Void>) -> some View {
            Button(caption, policy: .ignoreWhileRunning) { await open(kind, caption) }
                .accessibilityIdentifier(handle("window.open", caption))
        }

        /// The button that closes it.
        private func closes(_ caption: String, _ kind: WindowKind<Void>) -> some View {
            Button(caption, policy: .ignoreWhileRunning) { await close(kind, caption) }
                .accessibilityIdentifier(handle("window.close", caption))
        }

        /// Opens a window of the scene, and says what came of it.
        private func open(_ kind: WindowKind<Void>, _ caption: String) async {
            do {
                try await application.openWindow(kind)
                said = "\(caption): opened."
            } catch WindowError.alreadyOpen {
                said = "\(caption): WindowError.alreadyOpen - it is open already."
            } catch {
                said = "\(caption): \(error)"
            }
        }

        /// Closes one, and says what came of it.
        private func close(_ kind: WindowKind<Void>, _ caption: String) async {
            do {
                try await application.closeWindow(kind)
                said = "\(caption): closed."
            } catch WindowError.notOpen {
                said = "\(caption): WindowError.notOpen - it is not open."
            } catch {
                said = "\(caption): \(error)"
            }
        }

        /// Opens one more gallery window, as *File ▸ New Window* does.
        private func openAnother() async {
            do {
                try await application.openWindow()
                said = "Another gallery window is open."
            } catch {
                said = "Another gallery window: \(error)"
            }
        }

        /// The button that opens one swatch's window.
        private func swatch(_ number: Int) -> some View {
            Button("Swatch \(number)", policy: .ignoreWhileRunning) { await openSwatch(number) }
                .background(SwatchPage.color(of: number))
                .textColor(.white)
                .shape(.roundedRectangle(8))
                .accessibilityIdentifier("window.open.swatch.\(number)")
        }

        /// Opens a swatch's window, and says what came of it.
        private func openSwatch(_ number: Int) async {
            do {
                try await application.openWindow(.swatch, value: number)
                said = "Swatch \(number): opened."
            } catch WindowError.alreadyOpen {
                said = "Swatch \(number): WindowError.alreadyOpen - it is open already."
            } catch {
                said = "Swatch \(number): \(error)"
            }
        }

        /// Closes one, and says what came of it.
        private func closeSwatch(_ number: Int) async {
            do {
                try await application.closeWindow(.swatch, value: number)
                said = "Swatch \(number): closed."
            } catch WindowError.notOpen {
                said = "Swatch \(number): WindowError.notOpen - it is not open."
            } catch {
                said = "Swatch \(number): \(error)"
            }
        }

        /// Ends the scene - every gallery window and every window beside them.
        private func closeThis() async {
            do {
                try await scene.close()
            } catch {
                said = "The scene: \(error)"
            }
        }
        """#,
        "Navigation.sheets": #"""
        // Sources/Gallery/Navigation.swift
        /// Whether a page stands presented over all of it - the bars included,
        /// which is the whole difference from `push`. The user dismissing it
        /// writes false, the way a back gesture shortens a path.
        @State var presentsPage = false
        """#,
        "NavigationSample": #"""
        // Sources/Samples/Navigation/NavigationSample.swift
        /// Where the gallery is. Borrowed, not held: this sample can move the
        /// application and READ where it is, and it cannot keep a stale copy of
        /// either.
        let nav: Navigation

        @State private var arrivals = 0

        var body: some View {
            VStack {
                DebugInfoLabel()

                Button("Push a page") { nav.push(.level(1)) }
                    .alignment(horizontal: .center)

                // No act, no await, no question asked of the host: the answer is
                // the state this page is reading.
                Text(here)
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
                    .textAlignment(horizontal: .center)

                Button("Go home, and count the visit", action: goHome)
                    .alignment(horizontal: .center)

                Text("Arrived home \(arrivals) time(s)")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Button("Empty the stack") { nav.path = [] }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func goHome() {
            nav.home()
            arrivals += 1
        }

        /// Where the user is, in words - the section and how deep above it.
        ///
        /// Read from the same state the arrangement is built from, which is the
        /// whole point: there is one answer and it cannot drift from the screen.
        private var here: String {
            let place = switch nav.section {
            case .home: "home"
            case .hidden: "the unlisted page"
            case .tabs: "the tabs"
            }

            return nav.path.isEmpty
                ? "\(place), nothing pushed"
                : "\(place) + \(nav.path.count): \(nav.path.map { "\($0)" }.joined(separator: " › "))"
        }
        """#,
        "NextFieldSample": #"""
        // Sources/Samples/Text/NextFieldSample.swift
        @State private var name = ""
        @State private var street = ""
        @State private var city = ""
        @State private var sent = false

        var body: some View {
            VStack {
                Text("Type a name and press Return: each field hands the keyboard to the next.")
                    .font(.size(14))

                TextField($name)
                    .placeholder("Name")
                    .submitLabel(.next)

                Grid {
                    TextField($street)
                        .placeholder("Street")
                        .submitLabel(.next)

                    TextField($city)
                        .placeholder("City")
                        .submitLabel(.send)
                        .onSubmitted { sent = true }
                        .gridColumn(1)
                }
                .columns(.fill, .fill)
                .columnSpacing(8)

                Text(sent ? "Sent to \(name), \(street), \(city)" : "Not sent yet")
                    .font(.size(14))
            }
            .spacing(12)
        }
        """#,
        "OffsetStrips": #"""
        // Sources/Samples/Layout/ScrollViewSample.swift
        /// Forty numbered lines - the same strip in all three columns below, so the
        /// only difference on the screen is what the offset costs.
        @MainActor
        private func numberedLines() -> ScrollView {
            ScrollView {
                VStack {
                    ForEach(1...40) { line in
                        Text("Line \(line)")
                            .frameKey(line)
                            .font(.size(14))
                            .padding(horizontal: 8, vertical: 6)
                    }
                }
            }
        }

        /// The heading over one column.
        ///
        /// - Parameter text: what this column is.
        /// - Returns: the words, styled.
        @MainActor
        private func columnTitle(_ text: String) -> Text {
            Text(text)
                .font(.size(12).weight(.bold))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)
        }

        /// The spelling that makes a column what it is, under its reading.
        ///
        /// - Parameter text: the line of code this column is about.
        /// - Returns: the words, in the code face.
        @MainActor
        private func spelling(_ text: String) -> Text {
            Text(text)
                .font(.monospaced.size(11))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)
        }

        /// THE OFFSET DESCRIBED: the offset is a get in these braces, so this view is
        /// the reader and is built again on every report the strip makes.
        private struct DescribedOffset: View {
            /// Where the strip is - the state declared beside the buttons that move
            /// all three strips, handed down: the scroller gets it, and the label
            /// below reads it.
            @Binding var offset: Point
            let measured: @MainActor (FrameSet<Int>) -> Void

            var body: some View {
                Grid {
                    columnTitle("DESCRIBED")

                    numberedLines()
                        .scrollOffset($offset)
                        .onFramesChanged(for: Int.self, measured)
                        .gridRow(1)

                    // THE GET. Reading the offset here is what makes this Grid its
                    // reader - every report of the strip's writes it - and a render is
                    // what every single report then costs.
                    Text("\(Int(offset.y)) down")
                        .font(.size(14))
                        .textAlignment(horizontal: .center)
                        .gridRow(2)

                    DebugInfoLabel()
                        .alignment(horizontal: .center)
                        .textAlignment(horizontal: .center)
                        .gridRow(3)

                    spelling("a get in these braces")
                        .gridRow(4)
                }
                .rows(.automatic, .fill, .automatic, .automatic, .automatic)
                .rowSpacing(6)
            }
        }

        /// THE SAME GET, OFF A READING: the scroller writes a state of its own, as the
        /// column before does, and this column shows a READING of where the scroller
        /// stands, taken at most ten times a second - so the number is as right
        /// whenever it is read, and the count climbs no faster than that.
        private struct PacedOffset: View {
            /// Handed to the scroller, as the column before.
            @Binding var offset: Point

            /// Where the scroller stood when the reading was taken. An ordinary state,
            /// so the get below is a get like any other.
            @Binding var shown: Point

            var body: some View {
                Grid {
                    columnTitle("ON A CADENCE")

                    // THE READING IS ASKED FOR OF THE VIEW THAT SHOWS THE VALUE, and it
                    // is of where the scroller HAS GOT TO - which the state itself
                    // never says, standing at its destination.
                    numberedLines()
                        .scrollOffset($offset)
                        .samples(\.scrollOffset, into: $shown, .every(.milliseconds(100)))
                        .gridRow(1)

                    // The same get as the column before, over the READING rather than
                    // over the scroller's own state. The number is right the moment
                    // the reading was taken; what the window holds back is how often
                    // one is taken.
                    Text("\(Int(shown.y)) down")
                        .font(.size(14))
                        .textAlignment(horizontal: .center)
                        .gridRow(2)

                    DebugInfoLabel()
                        .alignment(horizontal: .center)
                        .textAlignment(horizontal: .center)
                        .gridRow(3)

                    spelling(".samples(\\.scrollOffset, into: $shown, .every(.milliseconds(100)))")
                        .gridRow(4)
                }
                .rows(.automatic, .fill, .automatic, .automatic, .automatic)
                .rowSpacing(6)
            }
        }

        /// THE OFFSET THROUGH A CHANNEL: nothing here reads it. The words are written
        /// by an engine sampling the offset on the host's own frames, so the number
        /// keeps up with the finger and this view is never built again.
        private struct DrivenOffset: View {
            /// Handed to the scroller and to the engine that samples it; read by nobody.
            @Binding var offset: Point

            /// The words the engine writes and the host shows.
            @State private var down = "0 down"

            var body: some View {
                Grid {
                    columnTitle("A CHANNEL")

                    numberedLines()
                        .scrollOffset($offset)
                        .gridRow(1)

                    // NO GET. The engine writes a state the host shows, so the reading
                    // moves without a view being built - and it is handed the sample:
                    // its `value`, where the offset IS, so it follows a glide frame by
                    // frame rather than jumping to where it is going, and its
                    // `velocity`, a point a second, which no body could read.
                    Text($down)
                        .font(.size(14))
                        .textAlignment(horizontal: .center)
                        .gridRow(2)
                        .engine(sampling: $offset) { _, offset in
                            down = "\(Int(offset.value.y)) down, \(Int(abs(offset.velocity.y))) a second"
                            return .wait
                        }

                    DebugInfoLabel()
                        .alignment(horizontal: .center)
                        .textAlignment(horizontal: .center)
                        .gridRow(3)

                    spelling(".engine(sampling: $offset) { … }")
                        .gridRow(4)
                }
                .rows(.automatic, .fill, .automatic, .automatic, .automatic)
                .rowSpacing(6)
            }
        }

        /// One state per strip, and the three roads the columns are about: a get,
        /// a get on a cadence, and a value nothing reads. THE DECLARATIONS ARE
        /// IDENTICAL - what differs is what each column asks for and how it reads
        /// - and the buttons below write all three.
        @State private var described = Point.zero
        @State private var lines: FrameSet<Int>?

        @State private var paced = Point.zero

        /// What the middle column shows: a reading of `paced`, taken at most ten
        /// times a second. An ordinary state, rebuilt from by an ordinary get.
        @State private var pacedShown = Point.zero

        @State private var driven = Point.zero

        var body: some View {
            Grid {
                // THREE IDENTICAL STRIPS over three states. What differs is where
                // each column's reading comes from, and the count under it is
                // what that costs - drag them and watch.
                Grid {
                    DescribedOffset(offset: $described) { lines = $0 }

                    PacedOffset(offset: $paced, shown: $pacedShown)
                        .gridColumn(1)

                    DrivenOffset(offset: $driven)
                        .gridColumn(2)
                }
                .columns(.fill, .fill, .fill)
                .columnSpacing(12)
                .gridRow(0)

                HStack {
                    Button("Top", policy: .cancelPrevious) { try await move(to: 0) }

                    Button("Line 9", policy: .cancelPrevious) {
                        if let target = lines?.scrollOffset(for: 9, alignment: .start) {
                            try await move(to: target.y)
                        }
                    }
                }
                .spacing(16)
                .alignment(horizontal: .center)
                .gridRow(1)
            }
            .rows(.fill, .automatic)
            .rowSpacing(10)
        }

        /// Scrolls all three strips to the same offset, one after another.
        ///
        /// Each offset is sent through its channel - asked for as its turn
        /// comes - and the movement's result is awaited: it answers when the
        /// glide has FINISHED, so the three strips move in turn rather than
        /// together, and a strip taken on its way ends the round.
        ///
        /// - Parameter y: how far down each strip is sent.
        private func move(to y: Double) async throws {
            for offset in [$described, $paced, $driven] {
                guard let channel = offset.motionChannel else { return }
                let glide = try channel.move(to: Point(x: 0, y: y), .eased(.milliseconds(300)))
                guard case .reached = try await glide.result() else { return }
            }
        }
        """#,
        "OnChangedSample": #"""
        // Sources/Samples/State/OnChangedSample.swift
        @State private var celsius = 20.0
        @State private var log: [String] = []
        @State private var fired = 0

        var body: some View {
            VStack {
                // THIS closure reads `celsius`, so every report from the slider
                // builds it again - which is what a get on a dragged value costs.
                DebugInfoLabel()

                Text("\(Int(celsius)) °C")
                    .font(.size(34).weight(.bold))
                    .alignment(horizontal: .center)

                Slider($celsius)
                    .accessibilityIdentifier("onChanged.celsius")
                    .accessibilityLabel("Celsius")
                    .minimum(-10)
                    .maximum(40)

                // Watches WHOLE degrees, so dragging fires once per whole degree
                // rather than once per pixel. It does not fire when the page
                // appears - a view arriving is not a value changing.
                VStack {
                    ForEach(log.reversed()) { line in
                        Text(line)
                            .font(.size(13))
                            .id(line)
                    }
                }
                .motionLaw(.none)
                .spacing(4)
                .onChanged(Int(celsius)) { old, new in
                    fired += 1
                    let arrow = new > old ? "warmer" : "colder"
                    log.append("\(old) -> \(new) °C, \(arrow) (#\(fired))")
                    if log.count > 6 { log.removeFirst() }
                }

            }
            .spacing(12)
        }
        """#,
        "OneHandleTwoFields": #"""
        // Sources/Samples/State/ControlSample.swift
        @State private var showsFirst = true
        @State private var showsSecond = false
        @State private var text = ""
        @State private var says = "Show one field, both or none, and focus."

        /// One handle, pinned on whichever of the two fields is shown.
        @State private var editor = Control<TextField>()

        var body: some View {
            VStack {
                Toggle("The first field", isOn: $showsFirst).kind(.switch)
                    .accessibilityIdentifier("control.first.shown")
                Toggle("The second field", isOn: $showsSecond).kind(.switch)
                    .accessibilityIdentifier("control.second.shown")

                if showsFirst {
                    TextField($text)
                        .accessibilityIdentifier("control.first")
                        .placeholder("The first field")
                        .id("first")
                        .control(editor)
                }
                if showsSecond {
                    TextField($text)
                        .accessibilityIdentifier("control.second")
                        .placeholder("The second field")
                        .id("second")
                        .control(editor)
                }

                // On one field the call is performed; on none or on both it throws before anything is sent.
                Button("Focus", policy: .ignoreWhileRunning, action: focus)
                    .accessibilityIdentifier("control.focus")

                Text(says)
                    .accessibilityIdentifier("control.fields.says")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func focus() async throws {
            do {
                says = try await editor.focus() ? "Focused." : "Declined."
            } catch {
                says = "\(error)"
            }
        }
        """#,
        "OutlineSample": #"""
        // Sources/Samples/Layout/OutlineSample.swift
        @State private var clips = true

        var body: some View {
            VStack {
                VStack {
                    Text("A column")
                        .font(.size(15))
                    Text("rounded, with a hairline")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                }
                .spacing(2)
                .padding(16)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(12))

                HStack {
                    Text("A row,")
                        .font(.size(15))
                    Text("square and thicker")
                        .font(.size(15))
                }
                .spacing(6)
                .padding(16)
                .stroke(Palette.accent)
                .lineWidth(3)
                .shape(.rectangle)

                // Its ends round whole however wide it stands.
                HStack {
                    Text("A capsule, as wide as its row")
                        .font(.size(15))
                }
                .padding(horizontal: 20, vertical: 10)
                .stroke(Palette.accent)
                .lineWidth(2)
                .shape(.capsule)

                ZStack {
                    Text("An ellipse")
                        .font(.size(15))
                        .alignment(horizontal: .center, vertical: .center)
                }
                .padding(24)
                .stroke(Palette.accent)
                .shape(.ellipse)

                // The box fills the ZStack; its corners are cut only while the
                // ZStack clips what it holds.
                ZStack {
                    Rectangle()
                        .fill(Palette.accent)
                }
                .shape(.roundedRectangle(24))
                .clipsContent(clips)
                .height(60)

                SwitchRow("Cut what it holds", $clips)
            }
            .spacing(12)
        }
        """#,
        "OwnGates": #"""
        // Sources/Samples/State/GateSample.swift
        /// How many runs began, and how many came to their end.
        struct Tally: Equatable {
            var started = 0
            var finished = 0
        }

        @State private var ignored = Tally()
        @State private var cancelled = Tally()
        @State private var waited = Tally()
        @State private var unheld = Tally()
        @State private var stubborn = Tally()

        var body: some View {
            VStack {
                Text("Press each button three times, quickly.")
                    .textColor(Palette.subtle)

                row("Ignore while running", ignored, policy: .ignoreWhileRunning) {
                    ignored.started += 1
                    try await Task.sleep(for: .milliseconds(1500))
                    ignored.finished += 1
                }
                .accessibilityIdentifier("gate.ignore")

                // The run a press cancels ends at its sleep: what it would write
                // after is never written.
                row("Cancel previous", cancelled, policy: .cancelPrevious) {
                    cancelled.started += 1
                    try await Task.sleep(for: .milliseconds(1500))
                    cancelled.finished += 1
                }
                .accessibilityIdentifier("gate.cancel")

                // Work that keeps going through a cancel - it swallows the sleep's
                // error - comes to its end all the same, and what it writes then
                // is refused: only the last press finishes.
                row("Cancel previous, keep working", stubborn, policy: .cancelPrevious) {
                    stubborn.started += 1
                    try? await Task.sleep(for: .milliseconds(1500))
                    stubborn.finished += 1
                }
                .accessibilityIdentifier("gate.cancel.stubborn")

                row("Wait for previous", waited, policy: .waitForPrevious) {
                    waited.started += 1
                    try await Task.sleep(for: .milliseconds(1500))
                    waited.finished += 1
                }
                .accessibilityIdentifier("gate.wait")

                row("Run concurrently", unheld, policy: .runConcurrently) {
                    unheld.started += 1
                    try await Task.sleep(for: .milliseconds(1500))
                    unheld.finished += 1
                }
                .accessibilityIdentifier("gate.concurrent")
            }
            .spacing(12)
        }

        /// One button, what its runs did so far, and its action under `policy`.
        private func row(
            _ caption: String, _ tally: Tally, policy: GatePolicy, action: @escaping EventHandler
        ) -> Button {
            Button("\(caption) - started \(tally.started), finished \(tally.finished)", policy: policy, action: action)
        }
        """#,
        "PacedStateSample": #"""
        // Sources/Samples/State/PacedStateSample.swift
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
                        .font(.size(17))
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
                        .font(.size(17))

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
                            .font(.size(17))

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
                    Button("Fade") { try $fade.motionChannel?.move(to: 0.1, .eased(.milliseconds(2000))) }
                        .accessibilityIdentifier("paced.fade")
                        .accessibilityLabel("Fade the box out")

                    Button("Back") { try $fade.motionChannel?.move(to: 1, .eased(.milliseconds(2000))) }
                        .accessibilityIdentifier("paced.back")
                        .accessibilityLabel("Bring the box back")
                }
                .spacing(12)
                .alignment(horizontal: .center)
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
        """#,
        "PageBarSearch": #"""
        // Sources/Samples/Navigation/BarSearchSample.swift
        /// The page's edges a bar stands at, and the one the platform searches a page from.
        private enum Place: CaseIterable {
            case searchEdge, top, bottom

            @MainActor var edge: ToolbarEdge {
                switch self {
                case .searchEdge: .searchEdge
                case .top: .top
                case .bottom: .bottom
                }
            }

            var name: String {
                switch self {
                case .searchEdge: ".searchEdge"
                case .top: ".top"
                case .bottom: ".bottom"
                }
            }
        }

        @State private var query = ""
        @State private var focused = false
        @State private var place = Place.searchEdge
        @State private var collapses = false

        var body: some View {
            VStack {
                Text(focused ? "Search is active" : "Select the search field on the bar.")
                    .font(.size(14))

                Picker(Place.allCases, selection: $place) { $0.name }
                    .accessibilityLabel("Bar")
                    .kind(.segmented)
                SwitchRow("Always a magnifier", $collapses)

                SearchedRows(query: query)
            }
            .spacing(12)
            // It stands on the bar it is written on. `.searchEdge` is the one the platform searches a page from: the
            // foot on an iPhone, the top elsewhere.
            .toolbar(place.edge) {
                SearchField($query)
                    .isFocused(into: $focused)
                    .placeholder("Search the list")
                    .collapses(collapses ? .always : .automatic)
                    .accessibilityIdentifier("bar-search.query")
            }
        }

        /// The rows whose names begin with what is searched for - every row while nothing is.
        private struct SearchedRows: View {
            let query: String

            private let items = ["Alpha", "Beta", "Gamma", "Delta"]

            private var matches: [String] {
                query.isEmpty ? items : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
            }

            var body: some View {
                VStack {
                    ForEach(matches) { Text($0).font(.size(15)) }

                    Text(matches.isEmpty ? "Nothing matches \"\(query)\"" : "\(matches.count) of \(items.count) shown")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(6)
            }
        }
        """#,
        "PageFootSample": #"""
        // Sources/Samples/Navigation/PageFootSample.swift
        @State private var presented = false
        @State private var path: [Int] = []
        @State private var messages = Self.talk
        @State private var draft = ""
        /// The list of messages, which opening and Send scroll.
        @State private var list = Control<ItemsView<Int>>()
        /// How tall the field stands at one line: the least it has stood at.
        @State private var oneLine = 0.0
        @State private var edgeLook = ScrollEdgeLook.automatic
        static let edgeLooks: [ScrollEdgeLook] = [.automatic, .hard, .none]

        /// One message: what it says, and whether it is ours.
        struct Message: Hashable {
            let text: String
            let mine: Bool
        }

        /// A conversation long enough to scroll under the field.
        static let talk: [Message] = [
            ("Are we still on for Saturday?", false), ("Yes! Ten o'clock at the station?", true),
            ("Perfect. Should I bring anything?", false), ("Just good shoes - the trail is muddy after the rain.", true),
            ("Noted. How long is the walk?", false), ("About four hours there and back, with a stop for lunch.", true),
            ("Lunch where?", false), ("There's a hut at the top. They make the best soup.", true),
            ("Sold. Is Anna coming too?", false), ("She said she'd try, but she has a deadline.", true),
            ("Tell her the soup is non-negotiable.", false), ("Ha, I will.", true),
            ("What if it rains again?", false), ("Then we take the lower path through the forest.", true),
            ("You've thought of everything.", false), ("I've done this walk a few times.", true),
            ("Can you send me the map?", false), ("I'll send it tonight.", true),
            ("Thanks! See you Saturday.", false), ("See you - don't forget the shoes!", true),
        ].map { Message(text: $0.0, mine: $0.1) }


        var body: some View {
            VStack {
                // How the rows show at the edges of the bar and the field as they pass under them.
                Picker(Self.edgeLooks, selection: $edgeLook) { "\($0)".titled }
                    .accessibilityLabel("Edge")
                    .kind(.segmented)

                Button("Open the conversation") { presented = true }
                    .accessibilityIdentifier("pageFoot.open")
                    .sheet(isPresented: $presented) { conversation }
            }
            .spacing(12)
        }

        private var conversation: some View {
            NavigationStack($path) {
                // Theirs on the left, ours on the right; the list opens at its
                // end, and a message sent scrolls there.
                ItemsView(Array(messages.indices)) { index in
                    VStack { bubble(messages[index]) }
                        .padding(horizontal: 16, vertical: 4)
                }
                .layout(.list())
                .control(list)
                .onCreated { try await list.scroll(to: messages.count - 1, alignment: .end) }
                .onChanged(messages.count, policy: .cancelPrevious) {
                    try await list.scroll(to: messages.count - 1, alignment: .end)
                }
                .ignoresSafeArea(.all)
                // The field and its inset grow together as the text wraps.
                // The rows scroll under both.
                .safeAreaInset(edge: .bottom) {
                    Grid {
                        ZStack {
                            TextEditor($draft)
                                .placeholder("Message")
                                .accessibilityIdentifier("pageFoot.message")
                                .growsWithText(true)
                                .background(Color.transparent)
                                .lineWidth(0)
                        }
                        // Keep the text clear of the round ends. The corners
                        // keep the same radius as more lines grow the field.
                        .padding(horizontal: 7, vertical: 0)
                        #if ANDROID
                        .background(Palette.field)
                        #else
                        .background(.glass(.regular.isInteractive(true)))
                        #endif
                        .shape(.roundedRectangle(oneLine / 2))
                        .samples(\.layoutFrame) { frame in
                            if oneLine == 0 || frame.height < oneLine { oneLine = frame.height }
                        }
                        Button("Send", action: send)
                            .alignment(vertical: .bottom)
                            .gridColumn(1)
                    }
                    .columns(.fill, .automatic)
                    .columnSpacing(10)
                    .padding(12)
                }
                .galleryPage("Conversation")
            } destination: { _ in
                Text("")
            }
            // The bar at the top and the field show the same edge, which comes
            // from the picker's state as it is written: nothing is built again,
            // and a field being typed into keeps the keyboard.
            .scrollEdge($edgeLook)
        }

        private func send() {
            guard !draft.isEmpty else { return }
            messages.append(Message(text: draft, mine: true))
            draft = ""
        }

        /// A message in its bubble, at its side of the conversation.
        private func bubble(_ message: Message) -> some View {
            ZStack {
                Text(message.text)
                    .textColor(message.mine ? Palette.onAccent : Palette.text)
            }
            .padding(horizontal: 12, vertical: 8)
            .background(message.mine ? Palette.accent : Palette.raised)
            // A capsule at one line - a corner never rounds past half the
            // height - and round corners on more.
            .shape(.roundedRectangle(20))
            .maximumWidth(300)
            .alignment(horizontal: message.mine ? .end : .start)
        }
        """#,
        "PageInASheet": #"""
        // Sources/Samples/Navigation/SheetsSample.swift
        @State private var presented = false
        @State private var said = "Nothing done yet."

        var body: some View {
            VStack {
                Text("Present the page and answer at its foot.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                Button("Present the page") { presented = true }
                    .accessibilityIdentifier("sheets.page")
                    .alignment(horizontal: .center)
                    .sheet(isPresented: $presented) {
                        Text("Keep this draft?")
                            .padding(24)
                            .galleryPage("Draft")
                            .toolbar(.bottom) {
                                Button("Discard") { answer("Discarded.") }
                                    .id("page.discard")
                                    .placement(at: .start)
                                Button("Keep") { answer("Kept.") }
                                    .id("page.keep")
                            }
                    }

                Text(said)
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }

        private func answer(_ words: String) {
            said = words
            presented = false
        }
        """#,
        "Palette.sample": #"""
        // Sources/Styles/Palette.swift
        static let accent = Color(light: AppColors.violet, dark: AppColors.violetLight)

        static let onAccent = Color(light: AppColors.white, dark: AppColors.white)

        static let subtle = Color(light: Color(hex: 0x000000, opacity: 0.55), dark: Color(hex: 0xFFFFFF, opacity: 0.55))

        static let disabled = Color(light: Color(hex: 0x000000, opacity: 0.25), dark: Color(hex: 0xFFFFFF, opacity: 0.25))

        static let outline = Color(light: Color(hex: 0x000000, opacity: 0.12), dark: Color(hex: 0xFFFFFF, opacity: 0.12))

        static let danger = Color(light: AppColors.red, dark: AppColors.redLight)

        /// What such an action stands on: its red let faintly through.
        static let dangerWash = Color(light: Color(hex: 0xD92D20, opacity: 0.12), dark: Color(hex: 0xFF8A80, opacity: 0.2))
        """#,
        "PanSample": #"""
        // Sources/Samples/Gestures/PanSample.swift
        /// Where the box was left. Ordinary state, read by the handlers alone: it
        /// changes once per gesture, and no view is built for it.
        @State private var panX = 0.0
        @State private var panY = 0.0

        /// Whether the reading written on every report is a SNAP.
        @State private var snaps = true

        /// What the box does as it is let go: stays, springs home, or glides on
        /// from the hand's speed.
        @State private var letting = "Stays"
        static let lettings = ["Stays", "Springs home", "Glides on"]

        /// Where the box IS, driven - the host reads the translation off these on
        /// its own frames, so a drag costs the arithmetic and no renders at all.
        @State private var liveX = 0.0
        @State private var liveY = 0.0

        /// Where the hand holds the box, in the box's own points - driven words, so
        /// a report writes them without a render.
        @State private var held = "Hold the box"

        /// How far the box has got, in words an engine sampling both states
        /// writes on the host's frames.
        @State private var moved = "Moved 0, 0"

        var body: some View {
            VStack {
                // The box is moved by DRIVEN states, so a drag builds nothing: the
                // reading below is written by an engine sampling the same two,
                // and the switch is handed its state - this stands at one build.
                DebugInfoLabel()

                // A fixed box for it to move inside, so the layout does not follow
                // the view about.
                ZStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(10)
                        .width(64)
                        .height(64)
                        .alignment(horizontal: .center, vertical: .center)
                        // DRIVEN, both of them: the host reads the translation off
                        // the state every frame, and no report renders anything.
                        .translationX($liveX)
                        .translationY($liveY)
                        .onPanUpdated { update in
                            // `at` is in the box's own points: the same where
                            // the box is held, wherever it has been moved.
                            held = "Held at \(Int(update.at.x)), \(Int(update.at.y)) of the box"
                            switch update.phase {
                            case .changed:
                                try follow(panX + update.total.x, panY + update.total.y)
                            case .ended where letting == "Springs home":
                                // Let go, a spring brings it home from where the
                                // hand left it.
                                (panX, panY) = (0, 0)
                                try $liveX.motionChannel?.move(to: 0, .spring(response: .milliseconds(600), damping: 0.5))
                                try $liveY.motionChannel?.move(to: 0, .spring(response: .milliseconds(600), damping: 0.5))
                            case .ended where letting == "Glides on":
                                // It goes on from the hand's speed. A cubic-out
                                // movement sets out three times as fast as it
                                // averages, so one a third of the speed's way long
                                // leaves at the hand's speed and slows to rest -
                                // kept inside the box.
                                let seconds = 0.9
                                panX = min(max(panX + update.total.x + update.velocity.x * seconds / 3, -140), 140)
                                panY = min(max(panY + update.total.y + update.velocity.y * seconds / 3, -60), 60)
                                try $liveX.motionChannel?.move(to: panX, .eased(.seconds(seconds)))
                                try $liveY.motionChannel?.move(to: panY, .eased(.seconds(seconds)))
                            case .ended:
                                panX += update.total.x
                                panY += update.total.y
                            case .cancelled:
                                try follow(panX, panY)
                            case .began:
                                break
                            }
                        }
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .height(200)

                // Two states sampled by one engine: before each frame is shown
                // it is handed where the box HAS GOT TO - both samples of that
                // one frame - and writes the words.
                Text($moved)
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
                    .engine(sampling: $liveX, $liveY) { _, x, y in
                        moved = "Moved \(Int(x.value)), \(Int(y.value))"
                        return .wait
                    }

                Text($held)
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
                    .accessibilityIdentifier("pan.held")

                SwitchRow("The drag snaps", $snaps)
                // What the box does as the hand lets it go.
                Picker(Self.lettings, selection: $letting) { $0 }
                    .accessibilityLabel("Let go")
                    .kind(.segmented)

                Button("Put it back", action: putItBack)
                    .alignment(horizontal: .center)
                // A SETPOINT, so the box TRAVELS home from wherever it was
                // left - the same two states, written the other way.
            }
            .spacing(12)

        }

        private func putItBack() {
            panX = 0
            panY = 0
            liveX = 0
            liveY = 0
        }

        /// The box under the finger.
        ///
        /// A READING WRITTEN ON EVERY REPORT IS PUT THERE AT ONCE, through the
        /// channel with `.none` - here, going nowhere, standing still. The state
        /// itself is where it is GOING, so writing THAT on every report starts a
        /// fresh little movement the next report interrupts, which is the lag the
        /// switch is here to show.
        private func follow(_ x: Double, _ y: Double) throws {
            if snaps {
                // HERE, GOING NOWHERE, STANDING STILL - so that `Put it back` has
                // a destination to change.
                try $liveX.motionChannel?.move(to: x, .none)
                try $liveY.motionChannel?.move(to: y, .none)
            } else {
                liveX = x
                liveY = y
            }
        }
        """#,
        "PanelHeaderSample": #"""
        // Sources/Samples/Layout/PanelHeaderSample.swift
        @State private var under = true
        @State private var edgeLook = ScrollEdgeLook.automatic

        var body: some View {
            Grid {
                HStack {
                    Toggle("Under the headers", isOn: $under).kind(.switch)
                    Picker([.automatic, .hard, .none], selection: $edgeLook) { "\($0)".titled }
                        .accessibilityLabel("Edge")
                        .kind(.segmented)
                }
                .spacing(16)
                .wraps(true)
                .gridRow(0)
                SplitView(.horizontal) {
                    ItemsView(1..<61) { Text("File \($0).md").padding(horizontal: 12, vertical: 8) }
                        .ignoresSafeArea(under ? .top : [])
                        .safeAreaInset(edge: .top) { heading("Files") }
                        .id("files")

                    ScrollView {
                        VStack { ForEach(1..<41) { Text("Line \($0) of the note") } }
                            .spacing(10).padding(12)
                    }
                    .ignoresSafeArea(under ? .top : [])
                    .safeAreaInset(edge: .top) { heading("Note") }
                    .id("note")
                }
                .scrollEdge($edgeLook, at: .top)
                .gridRow(1)
            }
            .rows(.automatic, .fill)
            .rowSpacing(12)
        }

        private func heading(_ title: String) -> some View {
            Text(title)
                .font(.weight(.semibold))
                .padding(horizontal: 12, vertical: 8)
        }
        """#,
        "PanelShortcut": #"""
        // Sources/Samples/BasicInput/ShortcutSample.swift
        @State private var left = ""
        @State private var right = ""
        @State private var last = "nothing yet"

        var body: some View {
            VStack {
                Text("Type in a panel, then press Command or Control with S.")
                    .font(.size(14))

                Grid {
                    panel("Left", $left)
                    panel("Right", $right)
                        .gridColumn(1)
                }
                .columns(.fill, .fill)
                .columnSpacing(12)

                Text("Last saved: \(last)")
                    .font(.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }

        // Each panel states the same shortcut, knowing nothing of the other: the one holding the keyboard takes it.
        private func panel(_ name: String, _ words: Binding<String>) -> some View {
            VStack {
                TextField(words)
                    .placeholder(name)
                Button("Save \(name)") { last = name }
                    .keyboardShortcut("s")
            }
            .spacing(8)
        }
        """#,
        "PersistentStateSample": #"""
        // Sources/Samples/State/PersistentStateSample.swift
        /// How dark the gallery's own demonstration paints - kept as the text it is
        /// spelled with, which is what makes conformance one line.
        enum Shade: String, PersistentValue {
            case quiet
            case bold
        }

        extension PersistentKey where Value == Int {
            /// How many times the user has pressed the button, ever.
            static let visits = PersistentKey("dev.stateui.gallery.visits")
        }

        extension PersistentKey where Value == String {
            /// What the user is called.
            static let who = PersistentKey("dev.stateui.gallery.who")

            /// A note of several lines, kept letter for letter.
            static let note = PersistentKey("dev.stateui.gallery.note")
        }

        extension PersistentKey where Value == Shade {
            /// Whether the panel below paints loudly.
            static let shade = PersistentKey("dev.stateui.gallery.shade")
        }

        @State(persistentKey: .visits) private var visits = 0
        @State(persistentKey: .who) private var who = ""
        @State(persistentKey: .shade) private var shade = Shade.quiet
        @State(persistentKey: .note) private var note = ""

        var body: some View {
            VStack {
                // Every one of the three kept values is read here, so this is what
                // a write rebuilds - and the reading names which one it was for.
                DebugInfoLabel()

                Text("Pressed \(visits) times, ever")
                    .font(.size(22))
                    .textAlignment(horizontal: .center)

                HStack {
                    Button("Press") { visits += 1 }

                    Button("Start over") { visits = 0 }
                        .isEnabled(visits != 0)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                TextField($who)
                    .accessibilityIdentifier("persistent-state.who")
                    .accessibilityLabel("Your name")
                    .placeholder("Your name")

                Text(who.isEmpty ? "Welcome back" : "Welcome back, \(who)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                // A key whose value is an enum - kept as the word it is spelled
                // with, so anything else that opens the store can read it.
                Toggle("Bold shade", isOn: shade == .bold).kind(.switch)
                    .onToggled { on in shade = on ? .bold : .quiet }

                Rectangle()
                    .fill(shade == .bold ? Palette.accent : Palette.well)
                    .height(48)
                    .cornerRadius(8)

                // Lines, an accent laid over its letter and a family joined into
                // one picture come back as they were written.
                TextEditor($note)
                    .accessibilityIdentifier("persistent-state.note")
                    .accessibilityLabel("A note")
                    .placeholder("A note of several lines")
                    .height(88)

                Button("Write lines with marks") { note = "Cafe\u{301} at noon,\nthe family 👨\u{200D}👩\u{200D}👧 too." }
                    .alignment(horizontal: .center)
            }
            .spacing(14)
        }
        """#,
        "PickList": #"""
        // Sources/Samples/Collections/SelectingItemsSample.swift
        @State private var selectedRowIDs: Set<Int> = []
        @State private var list = Control<ItemsView<Int>>()

        var body: some View {
            Grid {
                HStack {
                    Button("Top", policy: .cancelPrevious) { try await list.scroll(to: 0, alignment: .start) }

                    Button("Row 500", policy: .cancelPrevious) { try await list.scroll(to: 500, alignment: .start) }

                    Button("Clear") { selectedRowIDs = [] }
                        .isEnabled(!selectedRowIDs.isEmpty)
                }
                .spacing(10)
                .alignment(horizontal: .center)
                .gridRow(0)

                // A Set binding: as many selected as the user likes.
                ItemsView(0..<1_000) { number in
                    Text("Row \(number)")
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 10)
                }
                .selection($selectedRowIDs)
                .control(list)
                .gridRow(1)

                DebugInfoLabel()
                    .gridRow(2)

                Text("\(selectedRowIDs.count) selected")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .gridRow(2)
            }
            .rows(.automatic, .fill, .automatic)
            .rowSpacing(10)
        }
        """#,
        "PickerBar": #"""
        // Sources/Samples/BasicInput/PickerLabelSample.swift
        /// The shelves of a library, each with its picture where it has one.
        enum Shelf: String, CaseIterable {
            case all = "All", favorites = "Favorites", people = "People"
            case shared = "Shared"

            var icon: ImageSource? {
                switch self {
                case .all: nil
                case .favorites: .star
                case .people: .person
                case .shared: .share
                }
            }

            @MainActor var label: Label { Label(rawValue, icon: icon) }
        }

        @State private var presented = false
        @State private var path: [Int] = []
        @State private var shelf = Shelf.all
        @State private var picturesAlone = false

        var body: some View {
            VStack {
                SwitchRow("Pictures alone", $picturesAlone)
                Button("Open the library") { presented = true }
                    .accessibilityIdentifier("picker-labels.open")
                    .sheet(isPresented: $presented) { library }
            }
            .spacing(12)
        }

        private var library: some View {
            NavigationStack($path) {
                ItemsView(rows) { row in
                    Text(row).padding(horizontal: 16, vertical: 12)
                }
                // The rows run under the bar, which stands clear of the
                // screen's own edge.
                .ignoresSafeArea(.bottom)
                .safeAreaInset(edge: .bottom) {
                    Picker(Shelf.allCases, selection: $shelf) { $0.label }
                        .kind(.tabBar)
                        .shows(picturesAlone ? .iconOnly : .automatic)
                        .margin(horizontal: 16, vertical: 8)
                        .maximumWidth(480)
                        .accessibilityLabel("Shelf")
                        .accessibilityIdentifier("picker-labels.bar")
                }
                .galleryPage("Library")
            } destination: { _ in
                Text("")
            }
        }

        /// What the shelf holds: the bar picks a value, and the page shows it.
        private var rows: [String] {
            (1...60).map { "\(shelf)".titled + " \($0)" }
        }
        """#,
        "PickerForms": #"""
        // Sources/Samples/BasicInput/PickerLabelSample.swift
        /// The shelves of a library, each with its picture where it has one.
        enum Shelf: String, CaseIterable {
            case all = "All", favorites = "Favorites", people = "People"
            case shared = "Shared"

            var icon: ImageSource? {
                switch self {
                case .all: nil
                case .favorites: .star
                case .people: .person
                case .shared: .share
                }
            }

            @MainActor var label: Label { Label(rawValue, icon: icon) }
        }

        @State private var shelf = Shelf.favorites
        @State private var shows = TextAndIconShown.automatic
        @State private var side = IconSide.automatic

        var body: some View {
            VStack {
                Picker(TextAndIconShown.allCases, selection: $shows) { shown in
                    switch shown {
                    case .automatic: "Automatic"
                    case .textAndIcon: "Both"
                    case .textOnly: "Words"
                    case .iconOnly: "Pictures"
                    }
                }
                .accessibilityLabel("Shows")
                .accessibilityIdentifier("picker-labels.shows")

                Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                    .accessibilityLabel("Picture's side")
                    .accessibilityIdentifier("picker-labels.side")

                // Each value's label says the side its picture stands on.
                Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                    .shows(shows)
                    .accessibilityLabel("Shelf")
                    .accessibilityIdentifier("picker-labels.menu")

                Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                    .kind(.segmented)
                    .shows(shows)
                    .accessibilityLabel("Shelf as segments")
                    .accessibilityIdentifier("picker-labels.segments")

                Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                    .kind(.radio)
                    .shows(shows)
                    .accessibilityLabel("Shelf as radio buttons")
                    .accessibilityIdentifier("picker-labels.radio")

                // The bar of tabs stands in a stack as any other form.
                Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                    .kind(.tabBar)
                    .shows(shows)
                    .accessibilityLabel("Shelf as a bar of tabs")
                    .accessibilityIdentifier("picker-labels.tabs")

                Text("Selected: \(shelf)")
                    .font(.size(17))
            }
            .spacing(16)
        }
        """#,
        "PickerSample": #"""
        // Sources/Samples/BasicInput/PickerSample.swift
        /// The values on offer.
        enum SizeChoice: CaseIterable, Equatable {
            case small, medium, large
        }

        /// The value selected, nil while none is.
        @State private var size: SizeChoice? = .medium
        @State private var limited = false
        @State private var closed = 0
        @State private var opened = 0
        @State private var showing = false

        /// The device, by its name: whether its platform opens a list at the program's asking.
        @Environment(\.device) private var device

        private func applyLimit() {
            if limited && size == .large { size = .medium }
        }

        var body: some View {
            VStack {
                // The selection and the count are read here, so a pick builds this
                // closure - and a write of OURS raises no event at all.
                DebugInfoLabel()

                Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                    .accessibilityIdentifier("picker.size")
                    .accessibilityLabel("Size")
                    .placeholder("Size")
                    // Both ways, so a button elsewhere can open the list and the
                    // user's closing writes it back. The event answers the user
                    // and the platform - never this side's own write.
                    .isOpen($showing)
                    .onOpened { opened += 1 }
                    .onClosed { closed += 1 }
                    .onSelectionChanged(applyLimit)

                // Only where the platform opens a list at the program's asking.
                if device.honors(PopupElementContract.isOpen, on: PickerContract.self) {
                    Button("Open the list") { showing = true }
                        .alignment(horizontal: .center)
                }

                // The same selection, offered as segments and as radio buttons.
                Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                    .accessibilityIdentifier("picker.segments")
                    .accessibilityLabel("Size as segments")
                    .kind(.segmented)
                    .onSelectionChanged(applyLimit)

                Picker(SizeChoice.allCases, selection: $size) { "\($0)".titled }
                    .accessibilityIdentifier("picker.radio")
                    .accessibilityLabel("Size as radio buttons")
                    .kind(.radio)
                    .onSelectionChanged(applyLimit)

                Toggle("Limit to Medium", isOn: $limited)
                    .kind(.switch)
                    .accessibilityIdentifier("picker.limit")
                    .onChanged(limited) { applyLimit() }

                Text(size.map { "Selected: \($0)" } ?? "Nothing selected")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Text("Opened \(opened)x, closed \(closed)x")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "PickerWords": #"""
        // Sources/Samples/BasicInput/PickerLabelSample.swift
        /// The shelves of a library, each with its picture where it has one.
        enum Shelf: String, CaseIterable {
            case all = "All", favorites = "Favorites", people = "People"
            case shared = "Shared"

            var icon: ImageSource? {
                switch self {
                case .all: nil
                case .favorites: .star
                case .people: .person
                case .shared: .share
                }
            }

            @MainActor var label: Label { Label(rawValue, icon: icon) }
        }

        @State private var size = "Medium"
        @State private var shelf = Shelf.all
        @State private var chosen: Shelf?
        @State private var everything = "All"

        var body: some View {
            VStack {
                // Nothing said: each value's description.
                Picker(["Small", "Medium", "Large"], selection: $size)
                    .accessibilityLabel("Size")

                // Words made of the value.
                Picker(Shelf.allCases, selection: $shelf) { "\($0.rawValue) books" }
                    .accessibilityLabel("Shelf by its words")

                // A label each. The first one's words come from a state, with no
                // picture; nothing is selected until the reader chooses.
                Picker(Shelf.allCases, selection: $chosen) {
                    $0 == .all ? Label($everything, icon: nil) : $0.label
                }
                .placeholder("Choose a shelf")
                .accessibilityLabel("Shelf by its label")
                .accessibilityIdentifier("picker-labels.optional")

                TextField($everything)
                    .placeholder("What the first shelf is called")

                Button("Choose none") { chosen = nil }
            }
            .spacing(16)
        }
        """#,
        "PinchSample": #"""
        // Sources/Samples/Gestures/PinchSample.swift
        @State private var pinch = 1.0
        @State private var pinchedFrom = 1.0
        @State private var turn = 0.0
        @State private var turnedFrom = 0.0
        @State private var reports = 0

        var body: some View {
            VStack {
                // Nothing the fingers change is read here: the rectangle and the
                // line under it are handed `$pinch`, `$turn` and `$reports`, so a
                // pinch builds nothing and the count stands still.
                DebugInfoLabel()

                // The recognizer is on the ZStack; the rectangle inside it is what
                // moves. Putting both on one view is what stops a pinch after its
                // first report - see the notes.
                ZStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(10)
                        .width(80)
                        .height(80)
                        .alignment(horizontal: .center, vertical: .center)
                        // Driven: the host carries the scale and the angle as the
                        // handlers write them, and no render describes them.
                        .scale($pinch)
                        .rotation($turn)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .height(220)
                .onPinchUpdated { update in
                    reports += 1

                    // The spread since the pinch began scales the size it had
                    // then.
                    if update.phase == .began { pinchedFrom = pinch }
                    pinch = max(0.5, min(3, pinchedFrom * update.scale))
                }
                .onRotationUpdated { update in
                    reports += 1

                    // The angle since the fingers began turns the view from where
                    // it stood then.
                    if update.phase == .began { turnedFrom = turn }
                    turn = turnedFrom + update.angle
                }

                // Per cent rather than a formatted double: String(format:) is
                // Foundation, which this sample does not import.
                //
                // The count is here on purpose: a pinch that reports once is a pinch
                // that has been interrupted, and the number says so at a glance.
                Text(.multi($pinch, $turn, $reports).convert { pinch, turn, reports in
                    "Scale \(Int(pinch * 100))%, turned \(Int(turn))° - \(reports) report(s)"
                })
                    .font(.size(15))
                    .textAlignment(horizontal: .center)

                Button("Back as it was", action: backAsItWas)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func backAsItWas() {
            pinch = 1
            turn = 0
            reports = 0
        }
        """#,
        "PlatformSupportSample": #"""
        // Sources/Samples/Environment/PlatformSupportSample.swift
        /// The device, by its name: what its platform honors is its host's.
        @Environment(\.device) var device

        var body: some View {
            VStack {
                supported("Opening a picker's list", device.honors(PopupElementContract.isOpen, on: PickerContract.self))
                supported("Hearing a picker's list open", device.honors(PopupElementContract.opened, on: PickerContract.self))
                supported("A tooltip", device.honors(VisualElementContract.tooltip))
                supported("A picture beside a menu's entry", device.honors(IconElementContract.icon, on: MenuItemContract.self))
            }
            .spacing(10)
        }

        /// One member, and whether this platform honors it.
        private func supported(_ words: String, _ honored: Bool) -> some View {
            HStack {
                Text(words)
                    .font(.size(15))

                Spacer()

                Text(honored ? "honored" : "not here")
                    .font(.size(15))
                    .textColor(honored ? Palette.accent : Palette.subtle)
            }
        }
        """#,
        "PointerSample": #"""
        // Sources/Samples/Gestures/PointerSample.swift
        @State private var pointer: Point?
        @State private var hovering = false
        @State private var pressing = false
        @State private var last = "nothing yet"

        var body: some View {
            ZStack {
                VStack {
                    // Where the pointer is is read here, so every move builds this
                    // closure - which is what a get on a per-report value costs.
                    DebugInfoLabel()

                    Text(pointer.map { "at \(Int($0.x)), \(Int($0.y))" }
                        ?? "move a pointer over this box")
                        .font(.size(15))
                        .textAlignment(horizontal: .center)

                    // Which of the five arrived last. Pressed and released say
                    // where they happened; entered and exited carry no position at
                    // all, and moved's is the line above.
                    Text("last: \(last)")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)
                }
                .spacing(6)
                .padding(horizontal: 40, vertical: 100)
            }
            .style(.card)
            // The box reacts, so its look is part of what it says: the outline is
            // the hover, the fill is the button held down.
            .stroke(hovering ? Palette.accent : Palette.outline)
            .lineWidth(hovering ? 2 : 1)
            .shape(.roundedRectangle(10))
            .background(pressing ? Palette.selected : .transparent)
            .onPointerEntered { hovering = true; last = "entered" }
            // The position is in the VIEW's own coordinates, not the window's.
            .onPointerMoved { point in
                pointer = point
                last = "moved"
            }
            .onPointerPressed { point in
                pressing = true
                pointer = point
                last = "pressed at \(Int(point.x)), \(Int(point.y))"
            }
            .onPointerReleased { point in
                pressing = false
                // A finger and a pen touching the screen leave no pointer behind.
                if !hovering { pointer = nil }
                last = "released at \(Int(point.x)), \(Int(point.y))"
            }
            // A button held down and taken out of the box can send exited with no
            // release after it, so the fill comes down here too.
            .onPointerExited { hovering = false; pressing = false; pointer = nil; last = "exited" }
        }
        """#,
        "PollSample": #"""
        // Sources/Samples/DateTime/PollSample.swift
        /// One tick, then stopped - and the tick starts the next round when its
        /// work is done. So the gap is measured from where the work ENDED, and two
        /// rounds can never overlap however long one takes.
        @State private var poll = Ticker(every: .seconds(2), limit: 1)

        @State private var status = "Not started"
        @State private var rounds = 0
        @State private var checking = false

        var body: some View {
            VStack {
                // What the poll last answered is read here, so this closure is
                // built as each check begins and again as it answers.
                DebugInfoLabel()

                Text(status)
                    .font(.size(20).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text("\(rounds) round(s)")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                Spinner(checking)
                    .tint(Palette.accent)
                    .height(28)

                Button(poll.isRunning || checking ? "Stop" : "Start", action: startOrStop)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
            .onCreated {
                // Set here rather than in the initializer: the closure reaches this
                // view's @State and the ticker itself, neither of which exists yet
                // while the property that holds the ticker is being initialized.
                poll.onTick = {
                    checking = true
                    status = "Checking"

                    // Work of unknown length, on a task of its own - what a real
                    // check would be. The ticker is already stopped by now, which
                    // is what makes starting it again below the next round rather
                    // than a second one alongside this.
                    let answer = await Task.detached {
                        try? await Task.sleep(for: .milliseconds(1200))
                        return "All good"
                    }.value

                    // Stopped while it checked: the answer comes to nothing.
                    guard checking else { return }

                    rounds += 1
                    checking = false
                    status = "\(answer) - next check in 2s"

                    poll.start()
                }
            }
            // The tick reaches this view's states, the ticker among them, so it holds
            // them: leaving the page is stopping it, a check under way included.
            .onDestroying {
                poll.stop()
                checking = false
            }
        }

        private func startOrStop() {
            if poll.isRunning || checking {
                poll.stop()
                checking = false
                status = "Stopped"
                return
            }

            status = "Waiting"
            poll.start()
        }
        """#,
        "PositionDotsSample": #"""
        // Sources/Samples/Collections/PositionDotsSample.swift
        @State private var step = 0
        @State private var cap = 5.0
        @State private var room = 10.0

        private static let steps = ["Describe", "Diff", "Send", "Render"]

        var body: some View {
            VStack {
                // `step` and `cap` are read here, so each press of Back, Next or
                // the stepper builds this closure once.
                DebugInfoLabel()

                Text(Self.steps[step])
                    .font(.size(20).weight(.bold))
                    .textAlignment(horizontal: .center)

                PositionDots(count: Self.steps.count, position: step)
                    .dotColor(Palette.outline)
                    .currentDotColor(Palette.accent)
                    .alignment(horizontal: .center)

                PositionDots(count: Self.steps.count, position: step)
                    .dotShape(.square)
                    .dotSize(10)
                    .dotColor(Palette.outline)
                    .currentDotColor(Palette.accent)
                    .alignment(horizontal: .center)

                // The room between the dots apart from their size: the slider
                // writes `room`, which only the row reads, and the dots stay ten
                // points whatever it says.
                PositionDots(count: Self.steps.count, position: step)
                    .dotShape(.square)
                    .dotSize(10)
                    .spacing($room)
                    .dotColor(Palette.outline)
                    .currentDotColor(Palette.accent)
                    .alignment(horizontal: .center)

                Slider($room)
                    .accessibilityIdentifier("positionDots.spacing")
                    .accessibilityLabel("Room between the dots")
                    .minimum(2)
                    .maximum(30)
                    .width(200)
                    .alignment(horizontal: .center)

                // Each item's own mark - its letter, or a picture - the current
                // one whole and the others faded, the position from the state
                // itself: the row is built again as it moves.
                PositionDots(Self.steps, position: $step) { step in
                    Text(String(step.prefix(1)))
                        .font(.size(13).weight(.bold))
                }
                .alignment(horizontal: .center)

                PositionDots(Self.steps, position: $step) { _ in
                    Image("menu_star.png")
                        .width(14)
                        .height(14)
                }
                .alignment(horizontal: .center)

                HStack {
                    Button("Back") { step -= 1 }
                        .isEnabled(step > 0)

                    Button("Next") { step += 1 }
                        .isEnabled(step < Self.steps.count - 1)
                }
                .spacing(10)
                .alignment(horizontal: .center)

                // Twelve items twice, at two caps. `maximumVisible` is a ceiling
                // on the DOTS and not on the items: `count` is twelve in both
                // rows, and the stepper takes the second row's dots away one at a
                // time.
                Text("Twelve items, maximumVisible(12)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .alignment(horizontal: .center)

                PositionDots(count: 12, position: step)
                    .maximumVisible(12)
                    .dotColor(Palette.outline)
                    .currentDotColor(Palette.accent)
                    .alignment(horizontal: .center)

                Text("The same twelve, maximumVisible(\(Int(cap)))")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .alignment(horizontal: .center)

                PositionDots(count: 12, position: step)
                    .maximumVisible(Int(cap))
                    .dotColor(Palette.outline)
                    .currentDotColor(Palette.accent)
                    .alignment(horizontal: .center)

                Stepper($cap)
                    .accessibilityIdentifier("positionDots.cap")
                    .accessibilityLabel("How many dots")
                    .minimum(4)
                    .maximum(12)
                    .alignment(horizontal: .center)

                // One item twice. `hidesForSingleItem` is true by default: the
                // left-hand one says so and draws NOTHING at all - a lone dot says
                // nothing about where the user is - and the right-hand one turns
                // it off and draws its dot.
                HStack {
                    VStack {
                        Text("hidesForSingleItem(true)")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)

                        PositionDots(count: 1, position: 0)
                            .hidesForSingleItem(true)
                            .dotColor(Palette.outline)
                            .currentDotColor(Palette.accent)
                            .alignment(horizontal: .center)
                    }
                    .spacing(6)

                    VStack {
                        Text("hidesForSingleItem(false)")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)

                        PositionDots(count: 1, position: 0)
                            .hidesForSingleItem(false)
                            .dotColor(Palette.outline)
                            .currentDotColor(Palette.accent)
                            .alignment(horizontal: .center)
                    }
                    .spacing(6)
                }
                .wraps(true)
                .spacing(32)
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ProgressBarSample": #"""
        // Sources/Samples/BasicInput/ProgressBarSample.swift
        @State private var done = 3.0

        var body: some View {
            VStack {
                // How far along is read here, so every step builds this closure.
                DebugInfoLabel()

                Text("Step \(Int(done)) of \(Int(steps))")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                ProgressBar(done / steps)
                    .motionLaw(progressMotion)
                    .accessibilityIdentifier("progressBar.completed")
                    .tint(Palette.accent)
                    .height(8)

                Stepper($done)
                    .accessibilityIdentifier("progressBar.done")
                    .accessibilityLabel("Work done")
                    .minimum(0)
                    .maximum(steps)
                    .step(1)
                    .alignment(horizontal: .center)

                SectionTitle("What is left")

                // This one shows what is LEFT, so the two move opposite ways.
                ProgressBar(1 - done / steps)
                    .motionLaw(progressMotion)
                    .accessibilityIdentifier("progressBar.remaining")
                    .tint(Palette.subtle)
                    .height(8)

            }
            .spacing(12)
        }

        private var progressMotion: MotionLaw {
            #if APPKIT
            // AppKit animates each new fraction itself.
            .none
            #else
            // Both bars share the same motion.
            .standard
            #endif
        }

        /// How many steps the imaginary job has.
        private var steps: Double { 5 }
        """#,
        "PropertyReadsSample": #"""
        // Sources/Samples/State/PropertyReadsSample.swift
        /// Two properties of one model, read in two different closures.
        ///
        /// The point of the sample is which closure is built again: each property is
        /// a `@State` of its own, so a write to `visits` reaches the closures that
        /// read `visits` and nobody else.
        @MainActor
        private final class Profile {
            @State var name = ""
            @State var visits = 0
        }

        @State private var profile = Profile()

        var body: some View {
            // THE OUTER CLOSURE READS NEITHER PROPERTY, so no write builds it
            // again and nothing below is carried along. Each block answers for
            // itself.
            VStack {
                VStack {
                    Button("Another visit") { profile.visits += 1 }
                        .accessibilityIdentifier("propertyReads.visit")
                        .alignment(horizontal: .center)
                }

                VStack {
                    DebugInfoLabel()

                    Text("visits: \(profile.visits)")
                        .font(.size(17))
                }
                .spacing(4)
                .padding(14)
                .background(Palette.well)

                VStack {
                    TextField(profile.$name)
                        .accessibilityIdentifier("propertyReads.name")
                        .accessibilityLabel("Name")
                        .placeholder("Type a name")
                }

                VStack {
                    DebugInfoLabel()

                    Text("name: \(profile.name.isEmpty ? "-" : profile.name)")
                        .font(.size(17))
                        .lineBreak(.tailTruncation)
                }
                .spacing(4)
                .padding(14)
                .background(Palette.well)
            }
            .spacing(14)
        }
        """#,
        "RatingBar.flash": #"""
        // Sources/Samples/Interop/RatingBar.swift
        /// An act of the bar's contract, called on one bar through its handle.
        ///
        /// `call` puts where the bar stands in argument 0, and the host half turns
        /// it back into the control it made. Two bars on one page each answer to
        /// their own handle.
        extension Control where Target == RatingBar {
            /// Flashes the bar this handle is pinned on.
            public func flash() async throws {
                try await call(RatingBarContract.flash)
            }
        }
        """#,
        "ReaderSample": #"""
        // Sources/Samples/Fundamentals/ReaderSample.swift
        /// The one value this page is about. Nothing in this view's own braces
        /// reads it: every get is inside a row, so a write builds the closures that
        /// read it and nothing around them.
        @State private var value = 0.3   // the one value

        /// A state no view reads, lent to a child as `$pulses`: written by a
        /// button, followed by the child's engine, and never rendered.
        @State private var pulses = 0   // read by no view, followed by an engine

        var body: some View {
            // This stack reads nothing: each numbered row below is a closure of
            // its own, with its own reading.
            VStack {
                // THE WRITERS. A slider handed $value reads nothing at build; a
                // handler reads when it fires, not at build. Neither is a reader.
                Slider($value)
                    .accessibilityIdentifier("reader.value")
                    .accessibilityLabel("Value")
                    .minimum(0)
                    .maximum(1)
                    .tint(Palette.accent)

                HStack {
                    button("+10%") { value = min(1, value + 0.1) }
                    button("Pulse") { pulses += 1 }
                }
                .spacing(8)
                .alignment(horizontal: .center)

                // 1. A STATE BY BINDING: the child's engine follows `pulses` through
                //    the binding it was handed. Pulse wakes the engine, which writes
                //    a driven text - no render on either side.
                Pulsed(pulses: $pulses)

                row("2 · a get in this row's braces") {
                    Text("value · \(percent(value))")
                        .font(.size(15))
                    DebugInfoLabel()   // climbs: "N builds, for value"
                }

                row("3 · a binding alone") {
                    Slider($value)
                        .accessibilityIdentifier("reader.value.bound")
                        .accessibilityLabel("Value, handed on as a binding")
                        .minimum(0)
                        .maximum(1)
                        .tint(Palette.subtle)
                    DebugInfoLabel()   // stays: "1 build, first time"
                }

                row("4 · a converted text") {
                    Text($value.convert { percent($0) })
                        .font(.size(15))
                    DebugInfoLabel()
                }

                row("5 · a get in a nested container") {
                    Text("outside the braces: " + BuildCount.of(debugInfo()))
                        .font(.size(12))
                        .textColor(Palette.accent)
                    ZStack {
                        VStack {
                            Text("inside: \(percent(value))")
                                .font(.size(15))
                            DebugInfoLabel()
                        }
                        .spacing(4)
                    }
                    .style(.card)
                    .padding(8)
                    .shape(.roundedRectangle(6))
                    .stroke(Palette.outline)
                }

                // 6. A CHILD that reads the value it borrowed: the child is the
                //    reader, its count climbs, and this view's does not.
                Reading(value: $value)

                // 7. A CHILD that only hands the binding on: never built again.
                Holding(value: $value)
            }
            .spacing(10)
        }

        /// One row: a caption, then the content in a stack of its own - so the
        /// reading taken inside the content is that stack's and nobody else's,
        /// and the caption around it is never built again.
        private func row<Content: Views>(_ caption: String, @ViewBuilder _ content: @escaping () -> Content) -> some View {
            ZStack {
                VStack {
                    Text(caption)
                        .font(.size(11))
                        .textColor(Palette.subtle)

                    VStack(content: content)
                        .spacing(4)
                }
                .spacing(6)
            }
            .style(.card)
            .padding(10)
            .shape(.roundedRectangle(8))
            .stroke(Palette.outline)
        }

        /// Whole percent, written by hand - a formatter is Foundation.
        private func percent(_ value: Double) -> String {
            "\(Int((value * 100).rounded()))%"
        }

        /// One of the buttons, all of which look the same.
        private func button(_ caption: String, _ act: @escaping @MainActor () throws -> Void) -> Button {
            Button(caption, action: act)
        }

        /// A child that READS the value it borrowed: a reader, built again on every
        /// write, and it says so.
        private struct Reading: View {
            @Binding var value: Double

            var body: some View {
                ZStack {
                    VStack {
                        Text("6 · a child that reads the value it borrowed")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                        Text("value · \(percent(value))")
                            .font(.size(15))
                        DebugInfoLabel()
                    }
                    .spacing(4)
                }
                .style(.card)
                .padding(10)
                .shape(.roundedRectangle(8))
                .stroke(Palette.outline)
            }

            private func percent(_ value: Double) -> String {
                "\(Int((value * 100).rounded()))%"
            }
        }

        /// A child that only hands the binding on: no reader, never built again.
        private struct Holding: View {
            @Binding var value: Double

            var body: some View {
                ZStack {
                    VStack {
                        Text("7 · a child that only hands the binding on")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                        Slider($value)
                            .accessibilityIdentifier("reader.value.handedOn")
                            .accessibilityLabel("Value, in a child that only hands it on")
                            .minimum(0)
                            .maximum(1)
                            .tint(Palette.subtle)
                        DebugInfoLabel()
                    }
                    .spacing(4)
                }
                .style(.card)
                .padding(10)
                .shape(.roundedRectangle(8))
                .stroke(Palette.outline)
            }
        }

        /// A child on the parent's state by BINDING: its engine follows the state it
        /// was handed, and shows what it read as a driven text.
        private struct Pulsed: View {
            @Binding var pulses: Int

            @State private var said = "pulses · 0"

            var body: some View {
                ZStack {
                    VStack {
                        Text("1 · a state by binding")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                        Text($said)
                            .font(.size(15))
                        DebugInfoLabel()
                    }
                    .spacing(4)
                }
                .style(.card)
                .padding(10)
                .shape(.roundedRectangle(8))
                .stroke(Palette.outline)
                .engine(following: $pulses) { _ in
                    said = "pulses · \(pulses)"
                }
            }
        }
        """#,
        "RebuildSample": #"""
        // Sources/Samples/Fundamentals/RebuildSample.swift
        @State private var left = 0
        @State private var right = 0

        // Reads nothing - the buttons write in their actions, the panels are handed
        // bindings - so this body is built once.
        var body: some View {
            VStack {
                HStack {
                    Button("Change left") { left += 1 }

                    Button("Change right") { right += 1 }
                }
                .spacing(8)
                .wraps(true)
                .alignment(horizontal: .center)

                // TWO OF THEM, because the reading is only worth anything against
                // another: one panel answers and the other stands still, and the
                // counts say which.
                RebuildPanel(name: "left", value: $left)

                RebuildPanel(name: "right", value: $right)
            }
            .spacing(12)
        }

        /// One value, and the reading that says why this panel was described.
        private struct RebuildPanel: View {
            let name: String

            @Binding var value: Int

            var body: some View {
                ZStack {
                    VStack {
                        Text("\(name) is \(value)")
                            .font(.size(15).weight(.bold))
                            .textColor(Palette.text)

                        // WHY THIS VIEW IS BEING DESCRIBED, on the screen it is
                        // about: the view's name, how many times, and the state
                        // this one is for.
                        Text(debugInfo())
                            .font(.size(13))
                            .textColor(Palette.accent)

                        RebuildPassenger()
                    }
                    .spacing(4)
                    .padding(horizontal: 14, vertical: 12)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
            }
        }

        /// A view that reads nothing and is built with nothing, so every rebuild of the
        /// panel above it carries it: its reading stays at the first build.
        private struct RebuildPassenger: View {
            var body: some View {
                Text(debugInfo())
                    .font(.size(12))
                    .textColor(Palette.subtle)
            }
        }
        """#,
        "RecordEditingSample": #"""
        // Sources/Samples/State/RecordEditingSample.swift
        import Observation

        /// A record kept as a value.
        private struct Draft {
            var title = "Untitled"
            var progress = 0.4
        }

        /// A form that borrows two fields, whoever's they are.
        private struct DraftFields: View {
            @Binding var title: String
            @Binding var progress: Double

            var body: some View {
                VStack {
                    TextField($title)
                        .accessibilityLabel("Title")
                    Slider($progress)
                        .accessibilityLabel("Progress")
                    // A second view of the same field: it fades as the thumb moves.
                    Rectangle()
                        .fill(Palette.brand)
                        .height(6)
                        .opacity($progress)
                }
                .spacing(8)
            }
        }

        /// The fields of a value: each control is lent one field of the record and
        /// writes it there, and nothing here is built again.
        private struct LentDraft: View {
            @State private var draft = Draft()

            var body: some View {
                VStack {
                    SectionTitle("A value and its fields")
                    DebugInfoLabel()

                    DraftFields(title: $draft.title, progress: $draft.progress)

                    // The whole record written at once: both controls follow.
                    Button("Start over") { draft = Draft() }
                }
                .spacing(8)
            }
        }

        /// A model of the kind another package ships: nothing of StateUI in it.
        @MainActor @Observable
        private final class Player {
            var title = "Untitled"
            var progress = 0.4
        }

        /// The properties of a model: the same form, lent the model's properties as a
        /// record's fields are lent. What the model writes itself arrives too.
        private struct LentPlayer: View {
            @State private var player = Player()

            var body: some View {
                VStack {
                    SectionTitle("A model of another package")
                    DebugInfoLabel()

                    DraftFields(title: $player.title, progress: $player.progress)

                    // The model's own write, with nobody's binding in it: the slider is sent there.
                    Button("The model plays on") { player.progress = player.progress < 0.9 ? 1 : 0.1 }
                }
                .spacing(8)
            }
        }

        /// A row edited live: each field a state of its own, which the host carries.
        @MainActor
        private final class Todo {
            let id: Int
            @State var title: String
            @State var done = false

            init(id: Int, title: String) {
                self.id = id
                // The state made here: a wrapped property is not assigned in `init`.
                _title = State(wrappedValue: title)
            }
        }

        /// A row that borrows its fields whole.
        private struct TodoRow: View {
            @Binding var title: String
            @Binding var done: Bool

            var body: some View {
                // The field takes what the check box leaves.
                Grid {
                    Toggle($done).kind(.checkbox)
                        .accessibilityLabel("Done")
                    TextField($title)
                        .accessibilityLabel("Todo")
                        .gridColumn(1)
                }
                .columns(.automatic, .fill)
                .columnSpacing(8)
            }
        }

        /// The rows of a class of states: typing writes that row's own state, and
        /// nothing here is built again.
        private struct LiveTodos: View {
            @State private var todos = [Todo(id: 1, title: "Milk"), Todo(id: 2, title: "Bread")]

            var body: some View {
                VStack {
                    SectionTitle("A class of states")
                    DebugInfoLabel()

                    ForEach(todos, id: \.id) { todo in
                        TodoRow(title: todo.$title, done: todo.$done)
                    }
                }
                .spacing(8)
            }
        }


        var body: some View {
            VStack {
                LentDraft()

                LentPlayer()

                LiveTodos()
            }
            .spacing(16)
        }
        """#,
        "RefreshingList": #"""
        // Sources/Samples/Collections/RefreshSample.swift
        @State private var items = ["Weekly notes", "Old news"]
        @State private var refreshing = false
        @State private var fetched = 0

        var body: some View {
            Grid {
                HStack {
                    // A command refreshes too, the list's spinner showing as it does for a pull.
                    Button("Refresh", policy: .ignoreWhileRunning) { try await fetch() }
                        .isEnabled(!refreshing)

                    Button("Clear") { items = [] }

                    Text(refreshing ? "Refreshing" : items.count == 1 ? "1 item" : "\(items.count) items")
                        .font(.size(13))
                        .textColor(Palette.accent)
                        .alignment(vertical: .center)
                }
                .spacing(12)
                .gridRow(0)

                ItemsView(items) { item in
                    Text(item)
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 10)
                }
                // An empty list keeps its pull.
                .emptyView { Text("Nothing yet").textColor(Palette.subtle) }
                .isRefreshing($refreshing)
                .onRefreshRequested(policy: .ignoreWhileRunning) { try await fetch() }
                .gridRow(1)
            }
            .rows(.automatic, .fill)
            .rowSpacing(10)
        }

        /// Fetches what is new, the spinner showing until it is in.
        private func fetch() async throws {
            refreshing = true
            defer { refreshing = false }
            try await Task.sleep(for: .milliseconds(900))
            fetched += 1
            items.insert("Fresh \(fetched)", at: 0)
        }
        """#,
        "RemovingRowSample": #"""
        // Sources/Samples/Layout/RemovingRowSample.swift
        /// The rows, and which of them have gone.
        static let rows = ["Milk", "Bread", "Coffee", "Apples", "Butter", "Rice"]

        @State private var gone: Set<String> = []
        @State private var atOnce: Set<String> = []
        @State private var slow = true

        var body: some View {
            // A PLAIN VStack. Nothing here ASKS for animation: the row is HIDDEN,
            // which fades it where it stands, and the rows under it are then given
            // new places - which is somewhere they travel to. The one line about
            // motion is the switch turning it OFF.
            VStack {
                VStack {
                    // INSIDE the stack's own braces, because that is where `gone`
                    // and `atOnce` are read: deleting a row builds this closure,
                    // and a reading taken outside it would be about a stack the
                    // delete never rebuilds.
                    DebugInfoLabel()

                    ForEach(Self.rows) { row in
                        Grid {
                            Text(row)
                                .font(.size(15))
                                .alignment(vertical: .center)
                                .gridColumn(0)

                            Button("Delete") { remove(row) }
                                .accessibilityIdentifier("delete." + row)
                                .gridColumn(1)
                        }
                        .columns(.fill, .automatic)
                        .padding(horizontal: 14, vertical: 6)
                        .background(Palette.raised)
                        .minimumHeight(46)
                        .isVisible(!gone.contains(row) && !atOnce.contains(row))
                        // The other half of the sample: a row told to travel at no
                        // motion goes at once, and the stack still closes over it.
                        .motionLaw(atOnce.contains(row) ? .none : .inherited)
                    }
                }
                .spacing(6)

                SwitchRow("The row fades first", $slow)

                Button("Bring them back") {
                    gone.removeAll()
                    atOnce.removeAll()
                }
            }
            .spacing(12)
        }

        /// Takes a row away - fading it where it stands, or at once.
        private func remove(_ row: String) {
            if slow {
                gone.insert(row)
            } else {
                atOnce.insert(row)
            }
        }
        """#,
        "ResponsiveForm": #"""
        // Sources/Samples/Layout/GridSample.swift
        @State private var previewHeight = 48.0
        @State private var homeWidth = 240.0
        @State private var workWidth = 180.0

        var body: some View {
            VStack {
                HStack {
                    Adaptive(byHeight: Thresholds("One line").from(44, "Up to two lines")) { label in
                        Text(label).font(.size(14)).alignment(vertical: .center)
                            .accessibilityIdentifier("preview.lines")
                    }
                    .width(110).height($previewHeight)
                    Slider($previewHeight).minimum(28).maximum(60)
                        .accessibilityLabel("Preview height")
                        .accessibilityIdentifier("preview.height")
                        .width(140)
                }
                Contact(title: "Home", width: $homeWidth, height: $previewHeight)
                Separator()
                Contact(title: "Work", width: $workWidth, height: $previewHeight)
            }
            .spacing(16)
        }

        private struct Contact: View {
            let title: String
            let width: Binding<Double>
            let height: Binding<Double>
            @State private var name = ""
            @State private var city = ""

            var body: some View {
                let sideBySide = Thresholds(false).from(220, true)
                VStack {
                    Grid {
                        Text(title).font(.size(16).weight(.semibold))
                            .alignment(vertical: .center)
                        Slider(width).minimum(160).maximum(260)
                            .accessibilityLabel(title + " width")
                            .accessibilityIdentifier(title + ".width")
                            .gridColumn(1)
                    }
                    .columns(.automatic, .fill)
                    .rows(.automatic)
                    .columnSpacing(12)
                    .maximumWidth(300)

                    // The slider gives this grid its width. Each map converts the same Boolean choice.
                    Adaptive(byWidth: sideBySide) { across in
                        Text(across ? "Two columns" : "One column")
                    }
                    .height(24)
                    .width(width)
                    Grid {
                        TextField($name).placeholder("Name")
                        TextField($city).placeholder("City")
                            .accessibilityIdentifier(title + ".city")
                            .gridRow(byWidth: sideBySide.map { across in across ? 0 : 1 })
                            .gridColumn(byWidth: sideBySide.map { across in across ? 1 : 0 })
                    }
                    .columns(byWidth: sideBySide.map { across in [.fill(count: across ? 2 : 1)] })
                    .rows(byWidth: sideBySide.map { across in [.automatic(count: across ? 1 : 2)] })
                    .columnSpacing(8).rowSpacing(8)
                    .width(width)

                    Adaptive { size in
                        size.width >= 220 && size.height >= 44
                    } content: { expanded in
                        VStack {
                            Text(name.isEmpty ? "Name" : name).maximumLines(1)
                            if expanded {
                                Text(city.isEmpty ? "City" : city).font(.size(13))
                                    .maximumLines(1).textColor(Palette.subtle)
                                    .accessibilityIdentifier(title + ".preview.city")
                            }
                        }
                        .spacing(2)
                        .alignment(vertical: .center)
                    }
                    .width(width).height(height).background(Palette.well)
                }
                .spacing(8)
            }
        }
        """#,
        "RestStrips": #"""
        // Sources/Samples/Layout/ScrollViewSample.swift
        /// A strip of tiles a fixed distance apart - the shape both strips of the rest
        /// example are cut from. A tile is 140 wide with 20 between them, so one
        /// starts every 160, which is the interval the first strip is brought to rest on.
        @MainActor
        private func tileStrip() -> ScrollView {
            ScrollView {
                HStack {
                    ForEach(1...40) { tile in
                        Text("Tile \(tile)")
                            .font(.size(13))
                            .textAlignment(horizontal: .center)
                            .alignment(vertical: .center)
                            .width(140)
                            .height(100)
                            .background(Palette.well)
                    }
                }
                .spacing(20)
            }
            .orientations(.horizontal)
            .scrollIndicator(horizontal: .never)
        }

        @State private var offset = Point.zero

        /// Where the scroller stands, read off it: the last reading is taken
        /// before the scroller says it stopped.
        @State private var stands = Point.zero

        @State private var rested = 1

        var body: some View {
            Grid {
                tileStrip()
                    .scrollOffset($offset)
                    .samples(\.scrollOffset, into: $stands)
                    // Once a movement has ended - a drag let go of, a throw that
                    // ran out - a write carries the strip on to the tile it is
                    // nearest.
                    .onScrollStopped {
                        let tile = max((stands.x / 160).rounded(), 0)
                        rested = Int(tile) + 1
                        offset = Point(x: tile * 160, y: 0)
                    }
                    .gridRow(0)

                Text("at rest on tile \(rested)")
                    .font(.monospaced.size(12))
                    .textColor(Palette.accent)
                    .textAlignment(horizontal: .center)
                    .gridRow(1)

                Text("`.onScrollStopped` + a write to `.scrollOffset`")
                    .font(.size(11))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
                    .gridRow(2)

                // The same strip with nothing said about where it rests, so the
                // difference on screen is the handler and nothing else.
                tileStrip()
                    .gridRow(3)

                Text("the platform's own rest")
                    .font(.size(11))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
                    .gridRow(4)
            }
            .rows(.automatic, .automatic, .automatic, .automatic, .automatic)
            .rowSpacing(10)
            // The bands are as tall as they need to be, so the pair sits in the
            // middle of whatever height the window gave the cell.
            .alignment(vertical: .center)
        }
        """#,
        "RevealCurve": #"""
        // Sources/Samples/Shapes/CanvasAnimationSample.swift
        @State private var progress = 0.6
        @State private var color = Color.steelBlue

        var body: some View {
            VStack {
                ZStack {
                    Canvas { size in
                        Draw.strokeColor(Palette.outline)
                        Draw.strokeLine(x1: 0, y1: size.height - 2, x2: size.width, y2: size.height - 2)
                    }
                    Canvas(sampling: $progress, $color) { size, position, tint in
                        let curve = PathGeometry(from: Point(x: 4, y: size.height - 12)) { path in
                            path.cubic(
                                to: Point(x: size.width - 4, y: 8),
                                control1: Point(x: size.width * 0.45, y: 0),
                                control2: Point(x: size.width * 0.6, y: size.height))
                        }
                        Draw.strokeColor(tint.value)
                        Draw.lineWidth(5)
                        Draw.strokePath(curve.trimmed(to: position.value))
                    }
                }
                .height(112)
                Slider($progress).maximum(1)
                Button("Reverse") {
                    progress = progress < 0.5 ? 1 : 0
                    color = progress == 1 ? .steelBlue : .orange
                }
            }
            .spacing(12)
            .motionLaw(.eased(.milliseconds(900)), for: $progress)
            .motionLaw(.eased(.milliseconds(400)), for: $color)
        }
        """#,
        "RowEditingSample": #"""
        // Sources/Samples/State/RowEditingSample.swift
        /// A row kept as a value - what a file holds, or a scene keeps.
        private struct Chore {
            let id: Int
            var title: String
            var done = false
        }

        /// The rows of a list that reorders: every control shows its value, and its
        /// event writes the user's change into the row of that identity - which
        /// builds this again.
        private struct KeptChores: View {
            @State private var chores = [Chore(id: 1, title: "Dishes"), Chore(id: 2, title: "Laundry", done: true)]
            @State private var selectedChoreID: Int? = 1
            @State private var refreshing = false

            var body: some View {
                Grid {
                    VStack {
                        SectionTitle("A list's row and its event")
                        DebugInfoLabel()
                    }
                    .spacing(8)
                    .gridRow(0)

                    ItemsView(chores, id: \.id) { chore in
                        Text(chore.done ? "\(chore.title) ✓" : chore.title)
                            .padding(horizontal: 14, vertical: 10)
                    }
                    .selection($selectedChoreID)
                    .isRefreshing($refreshing)
                    .onRefreshRequested(policy: .ignoreWhileRunning) {
                        defer { refreshing = false }
                        try await Task.sleep(for: .seconds(1))
                    }
                    .gridRow(1)

                    VStack {
                        if let chore = chores.first(where: { $0.id == selectedChoreID }) {
                            TextField(chore.title)
                                .accessibilityLabel("Chore")
                                .onTextChanged { title in edit(chore.id) { $0.title = title } }

                            Toggle("Done", isOn: chore.done).kind(.checkbox)
                                .onToggled { done in edit(chore.id) { $0.done = done } }
                        }
                    }
                    .spacing(8)
                    .gridRow(2)
                }
                .rows(.automatic, .fill, .automatic)
                .rowSpacing(10)
            }

            /// The chore of `id`, changed in place - found by its identity, never by
            /// where it stands.
            private func edit(_ id: Int, _ change: (inout Chore) -> Void) {
                if let row = chores.firstIndex(where: { $0.id == id }) { change(&chores[row]) }
            }
        }

        var body: some View {
            KeptChores()
        }
        """#,
        "RowsHandedTheirHandles": #"""
        // Sources/Samples/State/ControlSample.swift
        /// The words every row's field shows.
        @State private var name = ""

        /// The rows as the page keeps them: each with the handle of its field.
        @State private var rows = [HandedRow.Kept(1), HandedRow.Kept(2)]
        @State private var chosen = 1
        @State private var says = "Choose a row, reverse the rows, edit from the bar."

        var body: some View {
            VStack {
                ForEach(rows, id: \.number) { row in
                    HandedRow(row: row, name: $name, chosen: $chosen)
                }

                HStack {
                    Button("Add a row") { rows.append(HandedRow.Kept((rows.map(\.number).max() ?? 0) + 1)) }
                        .accessibilityIdentifier("control.handed.add")
                    Button("Reverse") { rows.reverse() }
                        .accessibilityIdentifier("control.handed.reverse")
                    Button("Remove the last") { rows.removeLast() }
                        .accessibilityIdentifier("control.handed.remove")
                        .isEnabled(rows.count > 1)
                }
                .spacing(10)
                .wraps(true)

                Button("Edit the chosen row", policy: .ignoreWhileRunning) { await edit() }
                    .accessibilityIdentifier("control.handed.edit")

                Text(says)
                    .accessibilityIdentifier("control.handed.says")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
            .toolbar {
                // The bar is the page's, and so are the handles: its button reaches the chosen row's field.
                Button("Edit", policy: .ignoreWhileRunning) { await edit() }
                    .accessibilityIdentifier("control.handed.bar")
            }
        }

        /// Puts the keyboard on the chosen row's field, through the handle the page keeps for it.
        private func edit() async {
            guard let row = rows.first(where: { $0.number == chosen }) else {
                says = "Row \(chosen) left."
                return
            }
            do {
                says = try await row.editor.focus() ? "Row \(chosen) has the keyboard." : "Row \(chosen) declined it."
            } catch {
                says = "\(error)"
            }
        }

        /// One row: handed the handle its page keeps for it, which it pins on its field.
        private struct HandedRow: View {
            /// A row as its page keeps it: its number and the handle of its field.
            struct Kept {
                let number: Int
                let editor = Control<TextField>()

                init(_ number: Int) { self.number = number }
            }

            let row: Kept
            @Binding var name: String
            @Binding var chosen: Int

            var body: some View {
                Grid {
                    TextField($name)
                        .accessibilityIdentifier("control.handed.row.\(row.number)")
                        .placeholder("Row \(row.number)")
                        .id("editor")
                        .control(row.editor)

                    Button(chosen == row.number ? "Chosen" : "Choose \(row.number)") { chosen = row.number }
                        .accessibilityIdentifier("control.handed.choose.\(row.number)")
                        .gridColumn(1)
                }
                .columns(.fill, .automatic)
                .columnSpacing(10)
            }
        }
        """#,
        "SafeAreaSample": #"""
        // Sources/Samples/Layout/SafeAreaSample.swift
        @State private var presented = false
        @State private var under = true
        @State private var path: [Int] = []

        var body: some View {
            Button("Open a page") { presented = true }
                .sheet(isPresented: $presented) {
                    NavigationStack($path) {
                        Grid {
                            ScrollView {
                                VStack {
                                    Toggle("Under the bars", isOn: $under).kind(.switch)
                                    ForEach(1...40) { row in
                                        Text("Row \(row)")
                                    }
                                }
                                .spacing(14)
                                .padding(20)
                            }
                        }
                        .ignoresSafeArea(under ? .all : [])
                        .galleryPage("Safe area")
                    } destination: { _ in
                        Text("")
                    }
                }
        }
        """#,
        "SameInputsSample": #"""
        // Sources/Samples/Fundamentals/SameInputsSample.swift
        @State private var counter = 0
        @State private var items = ["Alpha", "Beta", "Gamma"]

        var body: some View {
            VStack {
                // This closure reads the count, so a press builds it again - and
                // constructs every view below afresh. Which of them is BUILT is
                // each view's own question.
                DebugInfoLabel()

                Button("Count \(counter)") { counter += 1 }
                    .alignment(horizontal: .center)

                // CARRIED: built with a constant, reading nothing.
                Block(caption: "a constant", value: "fixed", tint: Palette.accent)

                // BUILT AGAIN: the count is what it was built with.
                Block(caption: "the count", value: "\(counter)", tint: Palette.brand)

                // BUILT AGAIN TOO, for the other reason: lent the same state every
                // time, and reading it.
                Reads(count: $counter, tint: Palette.brand)

                Text("Rows built with their item")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                VStack {
                    // AND ROWS: each depends on its item and nothing else, so the
                    // button builds none of them.
                    ForEach(items) { item in
                        Row(item: item)
                            .id(item)
                    }
                }
                .spacing(6)
            }
            .spacing(12)
        }

        /// One block: the caption, and the value it was built with. It reads nothing,
        /// so what it is built with alone decides whether it is built again.
        private struct Block: View {
            let caption: String
            let value: String
            let tint: Color

            var body: some View {
                VStack {
                    Text("Built with \(caption)")
                        .font(.size(12).weight(.bold))
                        .textColor(tint)

                    Text(value)
                        .font(.size(20).weight(.bold))

                    DebugInfoLabel()
                }
                .spacing(4)
                .padding(14)
            }
        }

        /// A block lent the count, and reading it.
        private struct Reads: View {
            @Binding var count: Int
            let tint: Color

            var body: some View {
                VStack {
                    Text("Reads the count")
                        .font(.size(12).weight(.bold))
                        .textColor(tint)

                    Text("\(count)")
                        .font(.size(20).weight(.bold))

                    DebugInfoLabel()
                }
                .spacing(4)
                .padding(14)
            }
        }

        /// One row, built with its item and nothing else.
        private struct Row: View {
            let item: String

            var body: some View {
                VStack {
                    Text(item)
                        .font(.size(15))

                    DebugInfoLabel()
                }
                .spacing(2)
                .padding(horizontal: 12, vertical: 8)
            }
        }
        """#,
        "SaveAndDelete": #"""
        // Sources/Samples/State/GateSample.swift
        /// One gate for both of the document's actions.
        @State private var document = Gate(.ignoreWhileRunning)
        @State private var said = "Saved nothing yet."

        var body: some View {
            VStack {
                Text("Press Save, and watch Delete dim while it saves.")
                    .textColor(Palette.subtle)

                HStack {
                    Button("Save", policy: .through(document), action: save)
                        .isEnabled(!document.isBusy)
                        .accessibilityIdentifier("gate.save")

                    Button("Delete", policy: .through(document), action: delete)
                        .isEnabled(!document.isBusy)
                        .accessibilityIdentifier("gate.delete")
                }
                .spacing(10)

                HStack {
                    if document.isBusy {
                        Spinner(true)
                    }
                    Text(said)
                        .textColor(Palette.accent)
                }
                .spacing(8)
            }
            .spacing(12)
        }

        private func save() async throws {
            said = "Saving…"
            try await Task.sleep(for: .milliseconds(1500))
            said = "Saved."
        }

        private func delete() async throws {
            said = "Deleting…"
            try await Task.sleep(for: .milliseconds(1500))
            said = "Deleted."
        }
        """#,
        "ScenesSample": #"""
        // Sources/Samples/Windows/ScenesSample.swift
        /// The application as it runs - which opens a window in the scene declaring it.
        @Environment(\.application) private var application

        /// What the last button answered.
        @State private var said = "Nothing asked yet."

        var body: some View {
            VStack {
                Button("New scratchpad", policy: .ignoreWhileRunning) { await open(.scratchpad, "New scratchpad") }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("scene.scratchpad")

                Button("About", policy: .ignoreWhileRunning) { await open(.about, "About") }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("scene.about")

                VStack {
                    DebugInfoLabel()

                    Text(said)
                        .font(.monospaced.size(13))
                        .textColor(Palette.accent)
                        .textAlignment(horizontal: .center)

                    Text("Scenes open: \(application.scenes.count)")
                        .font(.size(13))
                        .textAlignment(horizontal: .center)
                }
                .spacing(4)
            }
            .spacing(12)
        }

        /// Opens a window of `kind`, in the scene declaring it, and says what came of it.
        private func open(_ kind: WindowKind<Void>, _ caption: String) async {
            do {
                try await application.openWindow(kind)
                said = "\(caption): opened."
            } catch WindowError.alreadyOpen {
                said = "\(caption): WindowError.alreadyOpen - it is open already."
            } catch {
                said = "\(caption): \(error)"
            }
        }
        """#,
        "ScratchpadPage": #"""
        // Sources/Samples/Windows/ScratchpadPage.swift
        /// A scratchpad window's page: the scratchpads' one text, kept with their scene, and a way to close the window - or
        /// every scratchpad window at once.
        struct ScratchpadPage: View {
            /// The text, the scene's: every scratchpad window shows and writes it.
            @State(sceneKey: .scratch) private var text = ""

            /// The scratchpads - the scene the page is in, closed whole from here.
            @Environment(\.scene) private var scene

            /// The application as it runs - how many scenes stand.
            @Environment(\.application) private var application

            /// The window this is the page of - what it is called, how big, and closed from here.
            @Environment(\.window) private var window

            var body: some View {
                Grid {
                    Text("Write anything: every scratchpad window shows this one text, and keeps it.")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .lineBreak(.wordWrap)

                    // The editor takes the space left by the text and the buttons, even when they wrap.
                    TextEditor($text)
                        .accessibilityIdentifier("scratchpad.text")
                        .gridRow(1)

                    Text("Scratchpad windows: \(scene.windows.count) · scenes open: \(application.scenes.count)")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .lineBreak(.wordWrap)
                        .gridRow(2)

                    HStack {
                        // The editor's return starts a new line, and nothing scrolls here: on a phone the keyboard goes
                        // down by this.
                        Button("Done", policy: .ignoreWhileRunning) { _ = try await window.hideOnScreenKeyboard() }
                            .accessibilityIdentifier("scratchpad.done")

                        Button("Close this window", policy: .ignoreWhileRunning) { try await window.close() }
                            .accessibilityIdentifier("scratchpad.close")

                        Button("Close every scratchpad", policy: .ignoreWhileRunning) { try await scene.close() }
                            .accessibilityIdentifier("scratchpad.closeScene")
                    }
                    .spacing(10)
                    .wraps(true)
                    .alignment(horizontal: .end)
                    .gridRow(3)
                }
                .rows(.automatic, .fill, .automatic, .automatic)
                .rowSpacing(10)
                .padding(16)
                .onCreated {
                    window.title = "Scratchpad"
                    window.width = 480
                    window.height = 400
                    window.minimumWidth = 320
                    window.minimumHeight = 340
                }
            }
        }
        """#,
        "ScratchpadScene": #"""
        // Sources/Samples/Windows/ScratchpadScene.swift
        extension WindowKind where Value == Void {
            /// A scratchpad window: as many as the user opens.
            static let scratchpad = WindowKind("gallery.scratchpad")
        }

        /// What the scratchpads KEEP - handed back with their scene when the system restores the application's windows.
        extension SceneKey where Value == String {
            /// The scratchpads' text.
            static let scratch = SceneKey("gallery.scratch")
        }

        /// The scratchpads: a scene of their own beside the galleries, its windows as many as
        /// `application.openWindow(.scratchpad)` opens - each showing the scene's one text. See `ScenesSample`.
        struct ScratchpadScene: Scene {
            var body: some Scene {
                WindowGroup(.scratchpad) { ScratchpadPage() }
            }
        }
        """#,
        "SearchFieldSample": #"""
        // Sources/Samples/Text/SearchFieldSample.swift
        @State private var query = ""
        @State private var searched = ""
        @State private var clears = true

        var body: some View {
            VStack {
                // The list below is filtered from `query`, so every keystroke builds
                // this closure; the field itself is handed the state.
                DebugInfoLabel()

                // Every keystroke lands on `query`; `.onSubmitted` hears the
                // keyboard's search key, and `.showsClearButton($clears)` keeps or
                // drops the button that empties the field.
                SearchField($query)
                    .showsClearButton($clears)
                    .accessibilityIdentifier("searchBar.query")
                    .accessibilityLabel("Search the list")
                    .placeholder("Search the list")
                    .onSubmitted { searched = query }

                Toggle("Its clear button", isOn: $clears).kind(.switch)
                    .accessibilityIdentifier("searchBar.clears")

                VStack {
                    ForEach(matches) { item in
                        Text(item)
                            .font(.size(15))
                            .padding(horizontal: 8, vertical: 4)
                            .id(item)
                    }
                }
                .spacing(4)

                Text(searched.isEmpty
                    ? "Type to narrow the list, then press the keyboard's search key."
                    : "Searched for: \(searched)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
            }
            .spacing(12)
        }

        /// What the query matches, or everything when there is no query - a search
        /// box that hides the list until something is typed says nothing about the
        /// list.
        private var matches: [String] {
            let items = ["Alpha", "Alma", "Beta", "Gamma", "Delta"]

            return query.isEmpty
                ? items
                : items.filter { $0.lowercased().hasPrefix(query.lowercased()) }
        }
        """#,
        "SelectableTextSample": #"""
        // Sources/Samples/Text/SelectableTextSample.swift
        /// Whether the address and the code can be selected, as the switch says.
        @State private var selectable = true

        var body: some View {
            VStack {
                Text("221B Baker Street, London NW1 6XE")
                    .font(.headline)
                    .isSelectable(selectable)

                Text("Order 7F3K-92QX-L0MA")
                    .isSelectable(selectable)

                Text("A caption the user only reads.")
                    .font(.caption)

                Toggle("Selectable", isOn: $selectable).kind(.switch)
                    .accessibilityIdentifier("selectable.on")
            }
            .spacing(12)
        }
        """#,
        "SemanticsSample": #"""
        // Sources/Samples/BasicInput/SemanticsSample.swift
        @Environment(\.application) private var application
        @State private var described = true

        @State private var taps = 0

        @State private var rating = 3

        /// Whether the first title is a heading, and whether the Home picture is
        /// left out - each said again while the page shows.
        @State private var largeIsHeading = false
        @State private var homeLeftOut = true

        /// The last thing said out loud, shown - because a machine with no screen
        /// reader running shows nothing at all otherwise, and what was said is the
        /// whole point of the button.
        @State private var said = ""

        /// Said once, and both written onto the button and printed under it - so
        /// what the sample shows cannot drift from what the platform was handed.
        private static let says = "Add to favorites"

        private static let hint = "Puts this item on your list"

        var body: some View {
            // What a user is told is read here, so throwing the switch builds
            // this closure again.
            VStack {
                DebugInfoLabel()

                HStack {
                    VStack {
                        // A picture standing for its words: they are not shown,
                        // and still name it to anybody not looking at it.
                        Button {
                            taps += 1
                        } label: {
                            Label("Media", icon: "nav_media.png")
                        }
                        .shows(.iconOnly)
                        .style(.iconButton)
                        .accessibilityIdentifier("semantics.picture")
                        .contentMode(.fit)
                        .width(64)
                        .height(64)
                        .stroke(Palette.outline)
                        .lineWidth(1)
                        .shape(.roundedRectangle(12))

                        Text("A user hears")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)

                        Text("Media")
                            .font(.size(13))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(4)
                    .width(130)

                    VStack {
                        // The same button, saying what it is and what using it does.
                        // One value, not two branches of an `if`, so throwing the
                        // switch CLEARS the property off the same control instead of
                        // building a different one.
                        describedButton

                        Text("A user hears")
                            .font(.size(11))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)

                        Text(described ? "\(Self.says)\n\(Self.hint)" : "Layout")
                            .font(.size(13))
                            .textColor(described ? Palette.accent : Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                    .spacing(4)
                    .width(130)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                Text("Tapped \(taps) time\(taps == 1 ? "" : "s")")
                    .font(.size(15))
                    .textAlignment(horizontal: .center)

                SwitchRow("Describe the second button", $described)
                    .alignment(horizontal: .center)

                SectionTitle("A heading is what this says it is")

                // Drawn alike and read differently: only the second is somewhere a
                // user jumping through the page can land.
                VStack {
                    Text("Drawn large")
                        .font(.size(20).weight(.bold))
                        .accessibilityHeading(largeIsHeading ? .h1 : .none)

                    // Read as a heading: somewhere a user jumping through the page
                    // can land.
                    Text("A heading, and drawn the same")
                        .font(.size(20).weight(.bold))
                        .accessibilityHeading(.h1)
                }
                .spacing(4)

                SwitchRow("Read the first as a heading", $largeIsHeading)
                    .alignment(horizontal: .center)

                SectionTitle("One thing made of parts")

                // Five stars drawn, one rating heard: a screen reader meets the row
                // as one adjustable thing holding its value, not as five pictures,
                // steps it with a swipe up or down, and offers Clear as an action.
                HStack {
                    ForEach(1...5) { star in
                        Text(star <= rating ? "★" : "☆")
                            .font(.size(28))
                            .textColor(Palette.accent)
                            .onTapped { rating = star }
                    }
                }
                .spacing(4)
                .alignment(horizontal: .center)
                .accessibilityIdentifier("semantics.rating")
                .accessibilityLabel("Rating")
                .accessibilityRole(.adjustable)
                .accessibilityValue("\(rating) of 5")
                .onAccessibilityAdjusted { step in
                    rating = min(5, max(0, rating + (step == .increment ? 1 : -1)))
                }
                .accessibilityAction("Clear") { rating = 0 }

                Text("A user hears: Rating, \(rating) of 5")
                    .font(.size(12))
                    .textColor(Palette.accent)
                    .textAlignment(horizontal: .center)

                SectionTitle("Said out loud")

                // Said out loud, now, whatever the user was on. An ACT, because
                // it is something that happens at a moment rather than a value a
                // view can hold.
                Button("Announce the count", policy: .ignoreWhileRunning, action: announceCount)
                    .accessibilityIdentifier("semantics.announce")
                .alignment(horizontal: .center)

                // Shown as well as said: with no screen reader running there is
                // nothing to see otherwise, and what was said is the point.
                Text(said.isEmpty ? "nothing said yet" : "said: \(said)")
                    .font(.size(12))
                    .textColor(said.isEmpty ? Palette.subtle : Palette.accent)
                    .textAlignment(horizontal: .center)

                SectionTitle("What a user walks past")

                HStack {
                    // One word takes the panel AND everything in it out of what a
                    // screen reader walks; the rule below is a single view taken out.
                    ZStack {
                        VStack {
                            Text("Walked")
                                .font(.size(15).weight(.bold))

                            Text("Both lines are read")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)
                        .padding(12)
                    }
                    .style(.card)

                    // The whole panel, and everything in it, is not there at all
                    // to a screen reader - one word instead of one per view.
                    ZStack {
                        VStack {
                            Text("Skipped")
                                .font(.size(15).weight(.bold))

                            Text("Neither line is read")
                                .font(.size(12))
                                .textColor(Palette.subtle)
                        }
                        .spacing(2)
                        .padding(12)
                    }
                    .style(.card)
                    .accessibilityPresence(.hiddenWithContents)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                // A rule is decoration: a stop that would waste the user's time.
                Surface(Palette.outline)
                    .height(1)
                    .accessibilityPresence(.hidden)

                // A picture is met by the words it is given; one left out is not,
                // though it has words - and is again as the switch turns it back.
                HStack {
                    Image(.share)
                        .accessibilityLabel("Share")
                    Image(.home)
                        .accessibilityLabel("Home")
                        .accessibilityPresence(homeLeftOut ? .hidden : .element)
                }
                .spacing(16)
                .alignment(horizontal: .center)

                SwitchRow("Leave the Home picture out", $homeLeftOut)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        private func announceCount() async throws {
            let words = "Tapped \(taps) time\(taps == 1 ? "" : "s")"
            try await application.announce(words)
            said = words
        }

        /// The described button, built as a VALUE so that turning the switch off
        /// takes the property off THIS control rather than describing another one.
        /// An absent property restores the host's native default, which is what
        /// makes a modifier written under a condition cost the property and not
        /// the control.
        private var describedButton: some View {
            let button = Button {
                taps += 1
            } label: {
                Label("Layout", icon: "nav_layout.png")
            }
            .shows(.iconOnly)
            .style(.iconButton)
            .accessibilityIdentifier("semantics.described")
            .contentMode(.fit)
            .width(64)
            .height(64)
            .stroke(Palette.outline)
            .lineWidth(1)
            .shape(.roundedRectangle(12))

            return described
                ? button.accessibilityLabel(Self.says).accessibilityHint(Self.hint)
                : button
        }
        """#,
        "ShapesSample": #"""
        // Sources/Samples/Shapes/ShapesSample.swift
        @State private var rightToLeft = false
        @State private var evenOdd = true

        private static let triangle = PathGeometry(from: Point(x: 28, y: 0)) { path in
            path.line(to: Point(x: 56, y: 56))
            path.line(to: Point(x: 0, y: 56))
            path.close()
        }

        /// A pentagram: five points, each joined to the one two along, so the
        /// outline crosses itself - which is the whole point of a fill rule.
        private static let star = [
            Point(x: 28, y: 0), Point(x: 44.5, y: 50.6), Point(x: 1.4, y: 19.3),
            Point(x: 54.6, y: 19.3), Point(x: 11.5, y: 50.6),
        ]

        var body: some View {
            VStack {
                // The fill rule is read here, so switching it builds this closure.
                DebugInfoLabel()

                SectionTitle("Filled")

                HStack {
                    Rectangle()
                        .fill(Palette.accent)
                        .width(56)
                        .height(56)

                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(14)
                        .width(56)
                        .height(56)

                    Rectangle()
                        .fill(Palette.accent)
                        .cornerRadius(topStart: 26, topEnd: 0, bottomStart: 6, bottomEnd: 14)
                        .stroke(.tomato)
                        .lineWidth(3)
                        .layoutDirection(rightToLeft ? .rightToLeft : .leftToRight)
                        .width(56)
                        .height(56)

                    Ellipse()
                        .fill(Palette.accent)
                        .width(56)
                        .height(56)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                SwitchRow("Right-to-left corners", $rightToLeft)
                    .alignment(horizontal: .center)

                // A capsule's ends stay round at every size: wide, tall, or square.
                HStack {
                    Capsule()
                        .fill(Palette.accent)
                        .width(120)
                        .height(40)

                    Capsule()
                        .fill(Palette.accent)
                        .width(40)
                        .height(80)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                SectionTitle("Stroked")

                // Two rows of three: six shapes side by side stand wider than a phone.
                VStack {
                    HStack {
                        Line(from: Point(x: 0, y: 0), to: Point(x: 56, y: 56))
                            .stroke(Palette.accent)
                            .lineWidth(4)
                            .lineCap(.round)
                            .width(56)
                            .height(56)

                        Line(from: Point(x: 0, y: 28), to: Point(x: 56, y: 28))
                            .stroke(Palette.accent)
                            .lineWidth(4)
                            .dash([3, 2])
                            .width(56)
                            .height(56)

                        Polyline([Point(x: 0, y: 44), Point(x: 14, y: 12), Point(x: 30, y: 34), Point(x: 56, y: 4)])
                            .stroke(Palette.accent)
                            .lineWidth(4)
                            .lineJoin(.round)
                            .width(56)
                            .height(56)
                    }
                    .spacing(28)

                    HStack {
                        // Both figures share one outline. Only the second leans.
                        Path(Self.triangle)
                            .fill(Palette.accent)
                            .width(56)
                            .height(56)

                        // A transform on the GEOMETRY - the same ViewTransform
                        // every view takes, drawn whole: a lean draws here, and the
                        // stroke follows the shape it makes. On any shape, not only
                        // a Path. Narrowed first, the lean stays inside its room.
                        Path(Self.triangle)
                            .fill(Palette.accent)
                            .geometryTransform(.scaleX(0.6).skew(20, 0))
                            .width(56)
                            .height(56)

                        Rectangle()
                            .fill(Palette.accent)
                            .cornerRadius(14)
                            .geometryTransform(.scaleX(0.6).skew(20, 0))
                            .width(56)
                            .height(56)
                    }
                    .spacing(28)
                }
                .spacing(16)
                .alignment(horizontal: .center)

                SectionTitle("Where the dashes start")

                // The same dashes twice, half a pattern apart: the offset, like
                // the pattern itself, is counted in stroke widths.
                VStack {
                    Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4))
                        .stroke(Palette.accent)
                        .lineWidth(4)
                        .dash([3, 2])
                        .dashPhase(0)
                        .width(200)
                        .height(8)

                    Line(from: Point(x: 0, y: 4), to: Point(x: 200, y: 4))
                        .stroke(Palette.accent)
                        .lineWidth(4)
                        .dash([3, 2])
                        .dashPhase(2.5)
                        .width(200)
                        .height(8)
                }
                .spacing(10)
                .alignment(horizontal: .center)

                SectionTitle("How far a sharp corner reaches")

                // The same sharp corner twice. A miter join carries the two outer
                // edges on until they cross, and the limit is how long that join
                // may be, in stroke widths; past it the point is cut flat.
                HStack {
                    Polyline([Point(x: 10, y: 4), Point(x: 28, y: 48), Point(x: 46, y: 4)])
                        .stroke(Palette.accent)
                        .lineWidth(8)
                        .lineJoin(.miter)
                        .miterLimit(10)
                        .width(56)
                        .height(72)

                    Polyline([Point(x: 10, y: 4), Point(x: 28, y: 48), Point(x: 46, y: 4)])
                        .stroke(Palette.accent)
                        .lineWidth(8)
                        .lineJoin(.miter)
                        .miterLimit(1)
                        .width(56)
                        .height(72)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                SectionTitle("An outline that crosses itself")

                Polygon(Self.star)
                    .fill(Palette.accent)
                    .fillRule(evenOdd ? .evenOdd : .nonzero)
                    .width(56)
                    .height(56)
                    .alignment(horizontal: .center)

                SwitchRow("Even-odd fill", $evenOdd)
                    .alignment(horizontal: .center)

                SectionTitle("Made of a material")

                // Over stripes, so what each figure lets through shows.
                ZStack {
                    HStack {
                        Spacer()
                            .background(.tomato)
                        Spacer()
                            .background(.gold)
                        Spacer()
                            .background(.steelBlue)
                        Spacer()
                            .background(Palette.accent)
                    }

                    HStack {
                        Capsule()
                            .fill(.blur(.regular))
                            .width(120)
                            .height(48)

                        Ellipse()
                            .fill(.glass(.clear))
                            .stroke(.white)
                            .width(64)
                            .height(64)

                        Polygon(Self.star)
                            .fill(.blur(.thin))
                            .fillRule(evenOdd ? .evenOdd : .nonzero)
                            .stroke(.white)
                            .width(64)
                            .height(64)
                    }
                    .spacing(16)
                    .alignment(horizontal: .center, vertical: .center)
                }
                .height(100)
                .shape(.roundedRectangle(14))
                .clipsContent(true)
            }
            .spacing(12)
        }
        """#,
        "ShareSample": #"""
        // Sources/Samples/Navigation/ShareSample.swift
        @Environment(\.window) private var window
        @State private var words = "The language I mentioned"
        @State private var address = "https://www.swift.org"
        @State private var answer = "nothing shared yet"

        var body: some View {
            VStack {
                TextField($words)
                    .accessibilityLabel("Words to share")
                TextField($address)
                    .accessibilityLabel("Address to share")

                // A platform may confirm only the choice of a target.
                Button("Share", policy: .ignoreWhileRunning, action: share)
                    .accessibilityIdentifier("share.share")

                Text(answer)
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
            }
            .spacing(10)
        }

        private func share() async throws {
            do {
                answer = switch try await window.share(text: words, address: address) {
                case .completed: "completed"
                case .targetSelected: "target selected"
                case .cancelled: "cancelled"
                case .unconfirmed: "no confirmation"
                }
            } catch {
                answer = "\(error)"
            }
        }
        """#,
        "SharedOutline": #"""
        // Sources/Samples/Shapes/CanvasSample.swift
        @State private var filled = true

        var body: some View {
            let heart = PathGeometry(from: Point(x: 40, y: 74)) { path in
                path.cubic(to: Point(x: 4, y: 28), control1: Point(x: 28, y: 62), control2: Point(x: 4, y: 46))
                path.cubic(to: Point(x: 40, y: 18), control1: Point(x: 4, y: 6), control2: Point(x: 28, y: 6))
                path.cubic(to: Point(x: 76, y: 28), control1: Point(x: 52, y: 6), control2: Point(x: 76, y: 6))
                path.cubic(to: Point(x: 40, y: 74), control1: Point(x: 76, y: 46), control2: Point(x: 52, y: 62))
                path.close()
            }
            let ink = Palette.accent
            let inside = filled ? ink : Color.transparent
            VStack {
                HStack {
                    VStack {
                        // Center the path at its own size to match the canvas coordinates.
                        Path(heart).fill(inside).stroke(ink).lineWidth(3)
                            .contentMode(.center)
                            .width(80).height(80)
                        Text("Path")
                    }
                    VStack {
                        Canvas {
                            Draw.fillColor(inside)
                            Draw.fillPath(heart)
                            Draw.strokeColor(ink)
                            Draw.lineWidth(3)
                            Draw.strokePath(heart)
                        }
                        .width(80).height(80)
                        Text("Canvas")
                    }
                }
                .spacing(28)
                .alignment(horizontal: .center)
                SwitchRow("Fill both", $filled)
                    .alignment(horizontal: .center)
            }
            .spacing(16)
        }
        """#,
        "SharedPictures": #"""
        // Sources/Samples/Animation/TransitionSample.swift
        static let tints: [Color] = [Palette.accent, Palette.brand, AppColors.violetLight]

        @State private var chosen: Int?

        var body: some View {
            ZStack {
                if let chosen {
                    // THE PICTURE: another view than its thumbnail, of the same
                    // transition id - it sets out from where the thumbnail is
                    // drawn. Its scope keeps it from the tiles below, numbered too.
                    Rectangle()
                        .fill(Self.tints[chosen])
                        .cornerRadius(12)
                        .height(150)
                        .transitionID(chosen)
                        .transitionScope("pictures")
                        // Slow enough to see the way.
                        .motionLaw(.eased(.milliseconds(700), curve: .sineInOut))
                        .onTapped { self.chosen = nil }
                        .accessibilityIdentifier("shared.picture")
                } else {
                    HStack {
                        ForEach([0, 1, 2]) { item in
                            Rectangle()
                                .fill(Self.tints[item])
                                .cornerRadius(6)
                                .width(56)
                                .height(40)
                                // THE THUMBNAIL has its picture's transition id;
                                // going back, it sets out from where the picture
                                // is drawn at that moment.
                                .transitionID(item)
                                .transitionScope("pictures")
                                .motionLaw(.eased(.milliseconds(700), curve: .sineInOut))
                                .onTapped { chosen = item }
                                .accessibilityIdentifier("shared.thumbnail.\(item)")
                        }
                    }
                    .spacing(8)
                    .alignment(horizontal: .start, vertical: .top)
                }
            }
            .height(150)
        }
        """#,
        "SharedTextRows": #"""
        // Sources/Samples/State/ControlSample.swift
        /// The words every row's field shows.
        @State private var name = ""
        @State private var rows = [1, 2]
        @State private var says = "Edit a row, reverse the rows, edit it again."

        var body: some View {
            VStack {
                ForEach(rows) { row in
                    SharedTextRow(row: row, name: $name, says: $says)
                }

                HStack {
                    Button("Add a row") { rows.append((rows.max() ?? 0) + 1) }
                        .accessibilityIdentifier("control.add")
                    Button("Reverse") { rows.reverse() }
                        .accessibilityIdentifier("control.reverse")
                    Button("Remove the last") { rows.removeLast() }
                        .accessibilityIdentifier("control.remove")
                        .isEnabled(rows.count > 1)
                }
                .spacing(10)
                .wraps(true)

                Text(says)
                    .accessibilityIdentifier("control.rows.says")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// One row: a field named `editor`, as every row's is, and the handle the row keeps for it.
        private struct SharedTextRow: View {
            let row: Int
            @Binding var name: String
            @Binding var says: String
            @State private var editor = Control<TextField>()

            var body: some View {
                Grid {
                    TextField($name)
                        .accessibilityIdentifier("control.row.\(row)")
                        .placeholder("Row \(row)")
                        .id("editor")
                        .control(editor)

                    // The handle is the row's own, so the keyboard goes to this row's field.
                    Button("Edit \(row)", policy: .ignoreWhileRunning, action: edit)
                        .accessibilityIdentifier("control.edit.\(row)")
                        .gridColumn(1)
                }
                .columns(.fill, .automatic)
                .columnSpacing(10)
            }

            private func edit() async throws {
                says = try await editor.focus() ? "Row \(row) has the keyboard." : "Row \(row) declined it."
            }
        }
        """#,
        "SharedTiles": #"""
        // Sources/Samples/Animation/TransitionSample.swift
        static let tints: [Color] = [
            Color(hex: 0x7C3AED), Color(hex: 0x2563EB), Color(hex: 0x0D9488),
            Color(hex: 0xD97706), Color(hex: 0xDB2777), Color(hex: 0x16A34A),
        ]

        @State private var asGrid = false

        var body: some View {
            VStack {
                SwitchRow("As a grid", $asGrid)
                    .accessibilityIdentifier("shared.tiles.grid")

                VStack {
                    if asGrid {
                        // THE GRID: the same ids, larger, three to a row.
                        Grid {
                            ForEach(Array(Self.tints.indices)) { tile in
                                Self.tile(tile, corner: 12)
                                    .gridRow(tile / 3)
                                    .gridColumn(tile % 3)
                            }
                        }
                        .rows(.fixed(84, count: 2))
                        .columns(.fill(count: 3))
                        .rowSpacing(8)
                        .columnSpacing(8)
                    } else {
                        // THE ROW: each tile small and round.
                        HStack {
                            ForEach(Array(Self.tints.indices)) { tile in
                                Self.tile(tile, corner: 20)
                                    .width(40)
                                    .height(40)
                            }
                        }
                        .spacing(8)
                    }
                }
                .height(200)
            }
            .spacing(12)
        }

        /// One tile: its color, its corner, and its transition id - its number,
        /// in the tiles' scope. The tile made takes over where the one of its id
        /// was drawn, how fast it was moving and its corner, and goes on from
        /// there onto its own place.
        static func tile(_ index: Int, corner: Double) -> some View {
            Rectangle()
                .fill(tints[index])
                .cornerRadius(corner)
                .transitionID(index)
                .transitionScope("tiles")
                .motionLaw(.spring(response: .milliseconds(480), damping: 0.78))
        }
        """#,
        "ShortList": #"""
        // Sources/Samples/Collections/LoadingItemsSample.swift
        @State private var shown = false
        @State private var asked = 0

        var body: some View {
            VStack {
                HStack {
                    Toggle("Show the list", isOn: $shown).kind(.switch)
                        .accessibilityIdentifier("loading.short.shown")

                    Text("asked \(asked) times")
                        .font(.size(13))
                        .textColor(Palette.accent)
                        .accessibilityIdentifier("loading.short.asked")
                        .alignment(vertical: .center)
                }
                .spacing(12)

                // Three items, all within five of the end - but while the list
                // has no room, it shows none of them, and no end is reached.
                ItemsView(0..<3) { number in
                    Text("Item \(number + 1)")
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 10)
                }
                .onEndReached(within: 5) { asked += 1 }
                .height(shown ? 160 : 0)
            }
            .spacing(10)
        }
        """#,
        "ShortcutKeys": #"""
        // Sources/Samples/BasicInput/ShortcutSample.swift
        @State private var saved = 0
        @State private var last = "nothing yet"
        @State private var note = ""

        var body: some View {
            VStack {
                Text("Press Command or Control with S, with Shift and S, E or D, then 1 or 2 alone.")
                    .font(.size(14))

                HStack {
                    // Command on Apple's platforms, Control elsewhere.
                    Button("Save") { pressed("Save") }
                        .keyboardShortcut("s")

                    Button("Save As") { pressed("Save As") }
                        .keyboardShortcut("s", modifiers: [.primary, .shift])

                    // A key alone is a shortcut too.
                    Button("First") { pressed("First") }
                        .keyboardShortcut("1", modifiers: [])

                    // A menu's entry takes its shortcut while the menu stays closed.
                    Menu("More") {
                        Button("Duplicate") { pressed("Duplicate") }
                            .keyboardShortcut("d", modifiers: [.primary, .shift])
                    }
                }
                .spacing(12)
                .wraps(true)

                // While this field is typed into, 1 and 2 write themselves.
                TextField($note)
                    .placeholder("Type here")
                    .accessibilityIdentifier("shortcut.note")

                Text("Pressed \(saved) time\(saved == 1 ? "" : "s"), last: \(last)")
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .accessibilityIdentifier("shortcut.last")
                    // A context menu shows the shortcut; the menu bar's entry acts on it.
                    .contextMenu {
                        Button("Export…") { pressed("Export from the context menu") }
                            .keyboardShortcut("e", modifiers: [.primary, .shift])
                    }
            }
            .spacing(16)
            .menuBar {
                Menu("File") {
                    Button("Export…") { pressed("Export") }
                        .keyboardShortcut("e", modifiers: [.primary, .shift])
                }
                .joins(.file)
            }
            .toolbar {
                Button("Mark") { pressed("Mark") }
                    .keyboardShortcut("2", modifiers: [])
            }
        }

        private func pressed(_ name: String) {
            saved += 1
            last = name
        }
        """#,
        "SidebarShortcut": #"""
        // Sources/Samples/BasicInput/ShortcutSample.swift
        @State private var open = false
        @State private var showsSidebar = true
        @State private var last = "nothing yet"

        var body: some View {
            VStack {
                Text("Open the sidebar view, hide its sidebar and press 3.")
                    .font(.size(14))

                Button("Open the sidebar view") { open = true }
                    .accessibilityIdentifier("shortcut.split.open")

                Text("Last pressed: \(last)")
                    .font(.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
            .sheet(isPresented: $open) {
                SidebarView {
                    VStack {
                        Button("The sidebar's 3") { last = "the sidebar's" }
                            .keyboardShortcut("3", modifiers: [])
                    }
                    .padding(16)
                    .pageTitle("Sidebar")
                } detail: {
                    VStack {
                        Button("The detail's 3") { last = "the detail's" }
                            .keyboardShortcut("3", modifiers: [])

                        Toggle("Sidebar", isOn: $showsSidebar).kind(.switch)
                            .accessibilityIdentifier("shortcut.split.sidebar")

                        Text("Last pressed: \(last)")

                        Button("Done") { open = false }
                            .accessibilityIdentifier("shortcut.split.done")
                    }
                    .spacing(12)
                    .padding(16)
                    .pageTitle("Detail")
                }
                .showsSidebar($showsSidebar)
            }
        }
        """#,
        "SidebarViewSample": #"""
        // Sources/Samples/Navigation/SidebarViewSample.swift
        /// Where the gallery is: this sample opens and closes the menu, and sends
        /// the user to the section the menu does not always list.
        let nav: Navigation

        var body: some View {
            VStack {
                Text("Open the menu - every row in it a view - and narrow the window to lay it over the page.")
                    .font(.size(14))

                SwitchRow("Menu open", nav.$menuOpen)
                    .alignment(horizontal: .center)

                SwitchRow("Menu button", nav.$showsMenuButton)
                    .alignment(horizontal: .center)

                // Where the platform places the menu for the room, as the split
                // view writes it.
                Text(nav.menuOverlays ? "The menu lies over the page" : "The menu stands beside the page")
                    .font(.size(14))
                    .alignment(horizontal: .center)

                HStack {
                    Toggle(nav.$listsHiddenRow).kind(.switch)
                        .accessibilityIdentifier("sidebarview.hiddenRow")
                        .accessibilityLabel("Show the row that is not in the list")

                    Text(nav.listsHiddenRow
                        ? "The menu lists \"Not in the list\""
                        : "The menu does not list it")
                        .font(.size(14))
                        .alignment(vertical: .center)
                }
                .spacing(10)

                Button("Go there anyway") { nav.open(.hidden) }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "SizingSample": #"""
        // Sources/Samples/Layout/SizingSample.swift
        var body: some View {
            VStack {
                row("width(120)",
                    // A request, not an instruction: the layout has the last word.
                    Rectangle()
                        .fill(Palette.accent)
                        .width(120)
                        .height(24))

                row("maximumWidth(200)",
                    Rectangle()
                        .fill(Palette.accent)
                        .height(24)
                        .maximumWidth(200))

                row("minimumWidth(160)",
                    Rectangle()
                        .fill(Palette.accent)
                        .height(24)
                        .minimumWidth(160))

                // A floor above the ceiling: the floor wins, and the words wrap
                // at the width they stand at - as tall as their lines there.
                row("minimumWidth(240), maximumWidth(120)",
                    Text("A floor above the ceiling wins, and the words wrap at it.")
                        .background(Palette.well)
                        .minimumWidth(240)
                        .maximumWidth(120)
                        .alignment(horizontal: .start)
                        .accessibilityIdentifier("sizing.floor"))

                // The pair is the point: both ask for 80 high, and only the one
                // without a ceiling on it is allowed to have it.
                row("height(80), then the same with maximumHeight(32)",
                    HStack {
                        Rectangle()
                            .fill(Palette.outline)
                            .width(60)
                            .height(80)
                            .alignment(vertical: .top)

                        Rectangle()
                            .fill(Palette.accent)
                            .width(60)
                            .height(80)
                            .maximumHeight(32)
                            .alignment(vertical: .top)
                    }
                    .spacing(10))

                // A child drawn past the layout's edge, cut off at it.
                row("clipsContent(true)",
                    VStack {
                        Rectangle()
                            .fill(Palette.accent)
                            .height(24)
                            .translationX(60)
                    }
                    .clipsContent(true)
                    .width(120))

                row("clipsContent(false)",
                    VStack {
                        Rectangle()
                            .fill(Palette.accent)
                            .height(24)
                            .translationX(60)
                    }
                    .clipsContent(false)
                    .width(120))
            }
            .spacing(14)
        }

        /// One example with the modifier that made it, so the column reads as a
        /// list of named cases.
        private func row<Shown: View>(_ caption: String, _ view: Shown) -> some View {
            VStack {
                Text(caption)
                    .font(.size(11))
                    .textColor(Palette.subtle)

                view
            }
            .spacing(6)
        }
        """#,
        "SliderSample": #"""
        // Sources/Samples/BasicInput/SliderSample.swift
        @State private var volume = 40.0
        @State private var soundOn = true
        @State private var dragging = false

        var body: some View {
            VStack {
                // The volume is READ here, so EVERY report the thumb makes builds
                // this closure - which is what a get on a dragged value costs.
                DebugInfoLabel()

                Text(soundOn ? "Volume: \(Int(volume))" : "Muted")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Slider($volume)
                    .accessibilityIdentifier("slider.volume")
                    .accessibilityLabel("Volume")
                    .minimum(0)
                    .maximum(100)
                    .isEnabled(soundOn)
                    .tint(Palette.accent)
                    .onPressed { dragging = true }
                    .onReleased { dragging = false }

                Text(dragging ? "Dragging..." : "At rest")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Toggle("Sound", isOn: $soundOn).kind(.switch)
                    .accessibilityIdentifier("slider.sound")
                    .tint(Palette.accent)
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "SpinnerSample": #"""
        // Sources/Samples/BasicInput/SpinnerSample.swift
        @State private var loading = true

        var body: some View {
            VStack {
                // The flag is handed over, `$loading`, so starting and stopping
                // builds nothing: the host turns the spinner on and off.
                DebugInfoLabel()

                Spinner($loading)
                    .tint(Palette.accent)
                    .height(48)

                Toggle("Working", isOn: $loading).kind(.switch)
                    .accessibilityIdentifier("spinner.loading")
                    .tint(Palette.accent)
                    .alignment(horizontal: .center)

            }
            .spacing(12)
        }
        """#,
        "SplitViewSample": #"""
        // Sources/Samples/Layout/SplitViewSample.swift
        @State(persistentKey: .splitComparison) private var comparison = SplitViewLayout()
        @State private var vertical = false
        @State private var draft = "let value = 2"
        @State private var look = Look.dots

        /// A standard look of the dividers, or a drawing of the sample's own.
        enum Look: CaseIterable, Equatable {
            case line, capsule, dots, own
        }

        var body: some View {
            VStack {
                // Its sizes, each axis's, kept across launches.
                SplitView(vertical ? .vertical : .horizontal, layout: $comparison) {
                    Text("let value = 1")
                        .font(.size(15))
                        .accessibilityLabel("Original")
                        .id("original")
                    TextEditor($draft)
                        .accessibilityLabel("Working copy")
                        .accessibilityIdentifier("splitview.draft")
                        .id("working")
                }
                .height(160)
                .accessibilityIdentifier("splitview.comparison")

                Toggle("Place working copy below", isOn: $vertical).kind(.switch)
                    .accessibilityIdentifier("splitview.vertical")

                Button("Swap panel sizes", action: swapSizes)
                    .accessibilityIdentifier("splitview.swap")

                Button("Reset sizes") { comparison = SplitViewLayout() }
                    .isEnabled(comparison != SplitViewLayout())
                    .accessibilityIdentifier("splitview.reset")

                // Drag the first handle: the third panel keeps its width.
                panels
                    .height(100)
                    .accessibilityIdentifier("splitview.panels")

                Picker(Look.allCases, selection: $look) { "\($0)".titled }
                    .accessibilityIdentifier("splitview.look")
            }
            .spacing(12)
        }

        private func swapSizes() {
            let axis: Orientation = vertical ? .vertical : .horizontal
            var sizes = comparison
            let original = sizes[panel: .text("original"), along: axis]
            let working = sizes[panel: .text("working"), along: axis]
            guard original != working else { return }
            sizes[panel: .text("original"), along: axis] = working
            sizes[panel: .text("working"), along: axis] = original
            comparison = sizes
        }

        private var panels: SplitView {
            let panels = SplitView(.horizontal) {
                Surface(.teal).minimumWidth(32)
                Surface(.indigo).minimumWidth(32).splitLength(.proportional(2))
                Surface(.orange).minimumWidth(32)
            }
            switch look {
            case .line: return panels.dividerLook(.line)
            case .capsule: return panels.dividerLook(.capsule)
            case .dots: return panels.dividerLook(.dots)
            case .own:
                // A divider wide enough for the capsule, so it stands between the panels and on neither.
                return panels.dividerThickness(10).divider { divider in
                    Capsule()
                        .fill(divider.isResizing ? Color.green : divider.isHovered ? .orange : .gray)
                        .width(6)
                        .height(40)
                        .opacity(divider.isRevealed ? 1 : 0)
                }
            }
        }
        """#,
        "StackInASheet": #"""
        // Sources/Samples/Navigation/SheetsSample.swift
        @State private var presented = false
        @State private var said = "Nothing done yet."

        var body: some View {
            VStack {
                Text("Present the sheet, press its actions and push a page.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                Button("Present the stack") { presented = true }
                    .accessibilityIdentifier("sheets.stack")
                    .alignment(horizontal: .center)
                    .sheet(isPresented: $presented) {
                        DraftSheet(said: $said)
                    }

                Text(said)
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }

        /// A draft's stack in a sheet: the bar's actions are its pages', and Help is
        /// the stack's own, on every page it shows.
        private struct DraftSheet: View {
            @Binding var said: String
            @State private var path: [Int] = []
            @State private var pinned = false

            var body: some View {
                NavigationStack($path) {
                    VStack {
                        Text(said)
                        Text(pinned ? "Pinned" : "Not pinned")
                            .textColor(Palette.subtle)
                        Button("Push a page") { path.append(path.count + 1) }
                            .accessibilityIdentifier("sheets.push")
                    }
                    .spacing(16)
                    .padding(24)
                    .galleryPage("Draft")
                    .toolbar {
                        Button("Undo") { said = "Undone." }
                            .id("sheet.undo")
                            .placement(at: .start)

                        ToolbarGroup {
                            Button("Save") { said = "Saved." }
                                .id("sheet.save")
                                .menu {
                                    Button("Save a copy") { said = "Saved a copy." }
                                        .id("sheet.saveCopy")
                                }

                            Button {
                                said = "Added."
                            } label: {
                                Label("Add", icon: "menu_duplicate.png")
                            }
                            .id("sheet.add")
                        }

                        Toggle(isOn: $pinned) { Label("Pin", icon: pinned ? "menu_star_on.png" : "menu_star.png") }
                            .id("sheet.pin")

                        Button("Delete") { said = "Deleted." }
                            .id("sheet.delete")
                            .placement(at: .overflow)
                            .role(.destructive)
                    }
                } destination: { number in
                    Text("Page \(number)")
                        .padding(24)
                        .galleryPage("Page \(number)")
                        .toolbar {
                            Button("Share") { said = "Shared page \(number)." }
                                .id("sheet.share")
                        }
                }
                // The stack's own action, on the bar of every page it shows.
                .toolbar {
                    Button("Help") { said = "Help for every page." }
                        .id("sheet.help")
                }
            }
        }
        """#,
        "StackInsetSample": #"""
        // Sources/Samples/Navigation/StackInsetSample.swift
        @State private var presented = false
        @State private var path: [Int] = []
        @State private var note = ""

        var body: some View {
            Button("Open the tour") { presented = true }
                .sheet(isPresented: $presented) { tour }
        }

        private var tour: some View {
            NavigationStack($path) {
                stop(1)
            } destination: { number in
                stop(number)
            }
            // Written on the stack, the inset is the stack's: no page of it
            // moves the field, or takes the keyboard from it.
            .safeAreaInset(edge: .bottom) {
                VStack {
                    TextField($note)
                        .placeholder("Your notes")
                }
                .padding(12)
            }
        }

        private func stop(_ number: Int) -> some View {
            VStack {
                Text("Stop \(number)")
                    .font(.size(28))
                Button("Next stop") { path.append(number + 1) }
                Button("Close") { presented = false }
            }
            .spacing(16)
            .alignment(horizontal: .center, vertical: .center)
            .galleryPage("Stop \(number)")
        }
        """#,
        "StackLayoutSample": #"""
        // Sources/Samples/Layout/StackLayoutSample.swift
        @State private var spaced = true
        @State private var asksAGap = true
        @State private var onBaseline = true
        @State private var wraps = true
        @State private var vertical = false
        @State private var widerLines = false

        /// Where a line shorter than the available space stands along the stack.
        @State private var lines = TextAlignment.start

        /// The folder last opened from either side of the separator.
        @State private var opened = "nothing"
        static let tags = [
            "One", "Two", "Three", "Four", "Five", "Six", "Seven",
        ]

        var body: some View {
            VStack {
                SectionTitle("Vertical")

                VStack {
                    StackCell(text: "One")
                    StackCell(text: "Two")
                    StackCell(text: "Three")
                }
                .spacing(8)

                SectionTitle("Horizontal")

                HStack {
                    StackCell(text: "One")
                    StackCell(text: "Two")
                    StackCell(text: "Three")
                }
                .spacing(8)

                SectionTitle("Alignment")

                // Where a child sits in the room its stack gives it.
                VStack {
                    StackCell(text: "start")
                        .alignment(horizontal: .start)

                    StackCell(text: "center")
                        .alignment(horizontal: .center)

                    StackCell(text: "end")
                        .alignment(horizontal: .end)

                    StackCell(text: "fill")
                        .alignment(horizontal: .fill)
                }
                .spacing(8)

                SectionTitle("First baseline")

                // A label and a value of other sizes reading as one line: each
                // rests its first line of words on the row's baseline.
                HStack {
                    Text("Total")
                        .font(.size(13))
                        .alignment(vertical: onBaseline ? .firstBaseline : .center)
                    Text("€120")
                        .font(.size(34).weight(.bold))
                        .alignment(vertical: onBaseline ? .firstBaseline : .center)
                }
                .spacing(8)

                Toggle("On one baseline", isOn: $onBaseline).kind(.switch)
                    .accessibilityIdentifier("stackLayout.baseline")

                SectionTitle("Spacer")

                // A spacer takes the room the other children leave.
                HStack {
                    StackCell(text: "Draft")
                    if spaced { Spacer() }
                    StackCell(text: "Send")
                }
                .spacing(8)

                Toggle("Spacer", isOn: $spaced).kind(.switch)
                    .accessibilityIdentifier("stackLayout.spaced")

                // A row only as long as its children: a spacer asking a width
                // keeps that gap, and gives it back first where room runs short.
                HStack {
                    StackCell(text: "Draft")
                    Spacer().preferredWidth(asksAGap ? 48 : 0)
                    StackCell(text: "Send")
                }
                .spacing(8)
                .alignment(horizontal: .start)

                Toggle("Ask 48 wide", isOn: $asksAGap).kind(.switch)
                    .accessibilityIdentifier("stackLayout.asksAGap")

                SectionTitle("Short of room")

                // A row short of room takes it from its words: the button stays
                // whole, and the title wraps to what is left - or, kept to one
                // line, ends where the room does.
                HStack {
                    Text("A title longer than the row has room for beside its button")
                    Button("Open") {}
                }
                .spacing(8)

                HStack {
                    Text("A title longer than the row has room for beside its button")
                        .maximumLines(1)
                    Button("Open") {}
                }
                .spacing(8)

                SectionTitle("Direction and wrapping")

                wrappedCells
                    .width(220)
                    .height(160)
                    .clipsContent(true)

                Toggle("Vertical", isOn: $vertical).kind(.switch)
                    .accessibilityIdentifier("stackLayout.vertical")

                Toggle("Wraps", isOn: $wraps).kind(.switch)
                    .accessibilityIdentifier("stackLayout.wraps")

                Toggle("Extra space between lines", isOn: $widerLines).kind(.switch)
                    .accessibilityIdentifier("stackLayout.widerLines")

                // Where a shorter row or column stands along its axis.
                Picker([TextAlignment.start, .center, .end], selection: $lines) { "\($0)".titled }
                    .accessibilityLabel("Lines")
                    .kind(.segmented)

                SectionTitle("Separator")

                // The platform's own line, across its stack: what stands on
                // either side of it acts as it would without it.
                VStack {
                    Button("Inbox") { opened = "Inbox" }
                        .accessibilityIdentifier("stackLayout.inbox")
                    Separator()
                    Button("Archive") { opened = "Archive" }
                        .accessibilityIdentifier("stackLayout.archive")
                }
                .spacing(8)

                Text("Opened \(opened)")
                    .accessibilityIdentifier("stackLayout.opened")
                    .font(.size(13))
                    .textColor(Palette.subtle)

                HStack {
                    Text("Bold")
                        .font(.weight(.bold))
                    Separator()
                    Text("Italic")
                        .font(.attributes(.italic))
                }
                .spacing(8)
            }
            .spacing(12)
        }

        private var wrappedCells: Stack {
            // Changing the axis moves the same seven cells. Without a separate
            // line spacing, the gap is 8 both along and between lines.
            let stack = Stack(vertical ? .vertical : .horizontal) {
                ForEach(Self.tags) { tag in
                    StackCell(text: tag).width(64).height(32)
                }
            }
            .wraps(wraps)
            .lineAlignment(lines)
            .spacing(8)

            return widerLines ? stack.lineSpacing(16) : stack
        }

        /// One block of color with a word in it, so an arrangement is visible.
        private struct StackCell: View {
            let text: String

            var body: some View {
                Text(text)
                    .font(.size(13))
                    .textColor(.white)
                    .background(Palette.accent)
                    // A cell is 64 wide: its words keep 48 of it, room for the longest of them.
                    .padding(horizontal: 8, vertical: 8)
                    .textAlignment(horizontal: .center)
            }
        }
        """#,
        "StateClassSample": #"""
        // Sources/Samples/State/StateClassSample.swift
        /// What a basket holds, as a class rather than a pile of `@State` in the view.
        ///
        /// The properties the interface draws are `@State` - the same word, the same
        /// storage and the same rule as in a view: a write asks the closures that READ
        /// that property for another build, and no other. A plain `var` is stored and
        /// nothing more, and this one is here to be SEEN not working: pressing the
        /// button below raises it and the screen does not follow.
        @MainActor
        private final class Basket {
            @State var items: [String] = []
            @State var note = ""

            /// Counted for the sample's sake; nothing on screen is meant to follow it.
            var plainTaps = 0

            var summary: String {
                items.isEmpty ? "The basket is empty" : items.joined(separator: ", ")
            }
        }

        /// A child the basket was LENT to.
        ///
        /// `@Binding`, the same wrapper an Int is borrowed with - a model is a value
        /// like any other as far as lending is concerned. `$basket` says: I lend you
        /// this, do with it what you want - and `basket.$note` is the note's own
        /// state, the `Binding<String>` a TextField takes and the host carries.
        private struct NoteRow: View {
            @Binding var basket: Basket

            var body: some View {
                VStack {
                    // The field is handed the note's own state and reads nothing; the
                    // label below READS `note`, which is what builds this again.
                    DebugInfoLabel()

                    TextField(basket.$note)
                        .accessibilityIdentifier("stateClass.note")
                        .accessibilityLabel("A note on the basket")
                        .placeholder("A note on the basket")

                    Text(basket.note.isEmpty ? "No note yet" : "Note: \(basket.note)")
                        .font(.size(17))
                        .textAlignment(horizontal: .center)
                }
                .spacing(14)
            }
        }

        @State private var basket = Basket()

        var body: some View {
            VStack {
                DebugInfoLabel()

                Text("\(basket.items.count) item(s)")
                    .font(.size(22))
                    .textAlignment(horizontal: .center)

                Text(basket.summary)
                    .font(.size(15))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                HStack {
                    Button("Add") { basket.items.append("Item \(basket.items.count + 1)") }

                    Button("Remove") { basket.items.removeLast() }
                        .isEnabled(!basket.items.isEmpty)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                NoteRow(basket: $basket)

                Button("Tap a plain property (\(basket.plainTaps))") { basket.plainTaps += 1 }

            }
            .spacing(14)
        }
        """#,
        "StateSample": #"""
        // Sources/Samples/Fundamentals/StateSample.swift
        @State private var counter = 0
        @State private var name = ""

        var body: some View {
            // THE TWO CLOSURES ARE DRAWN, each inside an outline of its own, because
            // what a write rebuilds is easier to believe as a rectangle than as a
            // rule. The outlines are decoration: the reader of a value is the VStack
            // whose braces the get sits in, and that is where each reading is
            // taken.
            ZStack {
                VStack {
                    Text("This closure reads `counter`")
                        .font(.size(11))
                        .letterSpacing(1)
                        .textColor(Palette.accent)

                    // THIS closure reads `counter`, so a write to it rebuilds THIS
                    // closure - and the reading says `for counter`.
                    DebugInfoLabel()

                    Text("Count: \(counter)")
                        .font(.size(22))
                        .textAlignment(horizontal: .center)

                    HStack {
                        Button("Increment") { counter += 1 }

                        Button("Reset") { counter = 0 }
                            .isEnabled(counter != 0)
                    }
                    .spacing(12)
                    .alignment(horizontal: .center)

                    ZStack {
                        VStack {
                            Text("And this one reads `name`")
                                .font(.size(11))
                                .letterSpacing(1)
                                .textColor(Palette.accent)

                            DebugInfoLabel()

                            TextField($name)
                                .accessibilityIdentifier("state.name")
                                .accessibilityLabel("Name")
                                .placeholder("And the same for text")

                            Text(name.isEmpty ? "Hello, stranger" : "Hello, \(name)!")
                                .font(.size(17))
                                .textAlignment(horizontal: .center)
                        }
                        .spacing(14)
                    }
                    .style(.card)
                    .padding(14)
                    .stroke(Palette.outline)
                    .lineWidth(1)
                    .shape(.roundedRectangle(10))
                }
                .spacing(14)
            }
            .style(.card)
            .padding(14)
            .stroke(Palette.outline)
            .lineWidth(1)
            .shape(.roundedRectangle(12))
        }
        """#,
        "StepperSample": #"""
        // Sources/Samples/BasicInput/StepperSample.swift
        @State private var servings = 4.0

        var body: some View {
            VStack {
                // The count is read here, so every step builds this closure.
                DebugInfoLabel()

                Text("Servings: \(Int(servings))")
                    .font(.size(22))
                    .textAlignment(horizontal: .center)

                Stepper($servings)
                    .accessibilityIdentifier("stepper.servings")
                    .accessibilityLabel("Servings")
                    .minimum(1)
                    .maximum(12)
                    .step(1)
                    .alignment(horizontal: .center)

                SectionTitle("A bigger step")

                // The same value, stepped by five - and written back by hand,
                // which is what the binding above does for you.
                Stepper(servings)
                    .accessibilityIdentifier("stepper.servings.bigStep")
                    .accessibilityLabel("Servings, five at a time")
                    .minimum(1)
                    .maximum(12)
                    .step(5)
                    .alignment(horizontal: .center)
                    .onValueChanged { value in servings = value }

                // One write: the value is the new one at once, the motion under
                // the steppers is smooth, and each shows its steps alone on the way.
                Button(servings < 7 ? "Twelve" : "One") { servings = servings < 7 ? 12 : 1 }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "StyleSample": #"""
        // Sources/Samples/Styles/StyleSample.swift
        @State private var enabled = true
        @State private var platformStyle = false
        @State private var span = "Week"

        var body: some View {
            // The gallery's styles, or the platform's own.
            let style: StyleKey<Button>? = platformStyle ? .platform : nil

            return VStack {
                DebugInfoLabel()

                // Neither of these says anything of its own look: the violet, the
                // corners and the padding come from Style<Button> in AppStyles.swift,
                // which every button wears.
                HStack {
                    Button("Save") {}.style(style)
                    Button("Cancel") {}.style(style)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                // A style can say what a control looks like in a STATE; hearing
                // the control enter one is what .onControlStateChanged is for, next
                // door in the Control states sample.
                Button(enabled ? "Enabled" : "Disabled") {}
                    .style(style)
                    .isEnabled(enabled)
                    .alignment(horizontal: .center)

                Toggle("Enabled", isOn: $enabled).kind(.switch)
                    .accessibilityIdentifier("styles.enabled")
                    .alignment(horizontal: .center)

                Toggle("Platform style", isOn: $platformStyle).kind(.switch)
                    .alignment(horizontal: .center)

                SectionTitle("A style for a role")

                // Each wears the style its role chooses, over the one every button
                // wears: the role's style says only what the role changes.
                HStack {
                    Button("Keep") {}.style(style).role(.cancel)
                    Button("Delete") {}.style(style).role(.destructive)
                }
                .spacing(12)
                .alignment(horizontal: .center)

                SectionTitle("A style with a picture")

                // The style's picture stands beside the words, a lock while the
                // button is disabled. A label that says it has none has none.
                HStack {
                    Button("Save") {}.style(.picturedSave)
                    Button {} label: {
                        Label("No picture", icon: nil)
                    }
                    .style(.picturedSave)
                }
                .spacing(12)
                .isEnabled(enabled)
                .alignment(horizontal: .center)

                SectionTitle("A style for a kind of picker")

                // The segments wear the style their kind chooses, over the one
                // every picker wears.
                Picker(["Day", "Week", "Month"], selection: $span) { $0 }
                    .kind(.segmented)
                    .style(platformStyle ? .platform : nil)
                    .alignment(horizontal: .center)

                SectionTitle("A style asked for by name")

                // A keyed style is asked for; a keyed style REPLACES the implicit
                // one, so it says everything it needs.
                Text("Headline")
                    .style(.headline)

                SectionTitle("A style written from another")

                // The same words twice. "Quote" states the shape; "QuoteLoud" is
                // `.basedOn(.quote)` plus one color - so everything that matches
                // below is inherited, and the one thing that differs is the one
                // thing it declares.
                Text("The same eleven words, and one of these declares a color.")
                    .style(.quote)

                Text("The same eleven words, and one of these declares a color.")
                    .style(.quoteLoud)
            }
            .spacing(14)
        }
        """#,
        "SummedOffTheUIThread": #"""
        // Sources/Samples/State/MainQueueSample.swift
        import Dispatch

        @State private var result = "Nothing summed yet"

        var body: some View {
            VStack {
                Text(result)
                    .font(.size(15))
                    .textColor(Palette.accent)

                Button("Sum a million on another thread") {
                    result = "Summing…"
                    let shown = $result
                    #if os(WASI)
                    shown.wrappedValue = "The Web has no main queue - post to the state instead"
                    #else
                    DispatchQueue.global().async {
                        let sum = (1 ... 1_000_000).reduce(0, +)
                        // The main queue runs this on the UI thread, where the state is written.
                        DispatchQueue.main.async { shown.wrappedValue = "\(sum), handed back on the main queue" }
                    }
                    #endif
                }
            }
            .spacing(12)
            .alignment(horizontal: .start)
        }
        """#,
        "SurfaceSample": #"""
        // Sources/Samples/Layout/SurfaceSample.swift
        /// Whether the room between the words is a spacer rather than a surface.
        @State private var spaced = false

        /// How many taps the clear surface heard.
        @State private var taps = 0

        var body: some View {
            VStack {
                SectionTitle("Offered or left")

                // Along a stack a surface is as long as it says: the one between the words says nothing, so it gets no
                // room and is gone; the one at the foot says 24 and stands 24 tall. A spacer pushes, taking the rest.
                VStack {
                    Text("Top")
                    if spaced {
                        Spacer()
                            .background(Palette.accent)
                            .shape(.roundedRectangle(10))
                    } else {
                        Surface(Palette.accent)
                            .shape(.roundedRectangle(10))
                    }
                    Text("Bottom")
                    Surface(Palette.brand)
                        .height(24)
                        .shape(.roundedRectangle(6))
                }
                .spacing(8)
                .height(160)

                Toggle("A spacer, not a surface", isOn: $spaced).kind(.switch)
                    .accessibilityIdentifier("surface.spaced")

                SectionTitle("Across")

                // As wide as it says, as tall as its row offers.
                HStack {
                    Surface(Palette.accent)
                        .width(4)
                    Text("Take the room you are given.")
                        .font(.attributes(.italic))
                        .padding(horizontal: 0, vertical: 8)
                }
                .spacing(10)

                SectionTitle("Made of")

                // Each over a stripe of color, so what it lets through shows.
                Grid {
                    tile("Color", Surface(Palette.accent), over: .tomato, words: Palette.onAccent).gridColumn(0)
                    tile("Gradient", Surface(Palette.identity), over: .gold, words: Palette.onAccent).gridColumn(1)
                    tile("Blur", Surface(.blur(.regular)), over: .steelBlue).gridColumn(2)
                    tile("Glass", Surface(.glass(.regular)), over: .white).gridColumn(3)
                }
                .columns(.fill, .fill, .fill, .fill)
                .height(110)
                .shape(.roundedRectangle(14))
                .clipsContent(true)

                SectionTitle("For the hand")

                // Clear, only outlined, it still hears a tap anywhere on it.
                ZStack {
                    Text(taps == 0 ? "Tap anywhere here" : taps == 1 ? "Tapped once" : "Tapped \(taps) times")
                        .alignment(horizontal: .center, vertical: .center)
                    Surface()
                        .shape(.roundedRectangle(14))
                        .stroke(Palette.outline)
                        .lineWidth(1)
                        .onTapped { taps += 1 }
                        .accessibilityIdentifier("surface.hand")
                }
                .height(80)
            }
            .spacing(12)
        }

        /// A rounded surface with its name in its middle, standing alike on every side in a stripe of `stripe`.
        private func tile(_ name: String, _ surface: Surface, over stripe: Color, words: Color = Palette.text) -> ZStack {
            ZStack {
                Surface(stripe)
                surface
                    .shape(.roundedRectangle(10))
                    .margin(12)
                Text(name)
                    .font(.size(12).weight(.bold))
                    .textColor(words)
                    .alignment(horizontal: .center, vertical: .center)
            }
        }
        """#,
        "SwipeSample": #"""
        // Sources/Samples/Gestures/SwipeSample.swift
        @State private var swipe = ""

        @State private var narrowed = ""

        var body: some View {
            VStack {
                // What was swiped is read here, so every swipe builds this closure.
                DebugInfoLabel()

                ZStack {
                    Text("Swipe across this box")
                        .font(.size(15))
                        .padding(32)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                // A recognizer that listens for nothing recognizes nothing, so
                // `directions` defaults to every way.
                .onSwiped { direction in
                    swipe = Self.name(of: direction)
                }

                Text(swipe.isEmpty ? "nothing yet" : "Swiped \(swipe)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                ZStack {
                    Text("Left or right, and a long way")
                        .font(.size(15))
                        .padding(32)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                // Narrowed: two of the four ways, and a finger that must travel
                // 150 device units before anything fires.
                .onSwiped(directions: [.left, .right], threshold: 150) { direction in
                    narrowed = Self.name(of: direction)
                }

                Text(narrowed.isEmpty ? "nothing yet" : "Swiped \(narrowed)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        private static func name(of direction: ScreenDirection) -> String {
            switch direction {
            case .left: return "left"
            case .right: return "right"
            case .up: return "up"
            case .down: return "down"
            }
        }
        """#,
        "TabsInASheet": #"""
        // Sources/Samples/Navigation/SheetsSample.swift
        @State private var presented = false
        @State private var bound = true
        @State private var said = "Nothing done yet."

        var body: some View {
            VStack {
                Text("Present the tabs, change and swap them, press each tab's actions and close Drafts while it shows.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                Toggle("Bind the selection", isOn: $bound)
                    .accessibilityIdentifier("sheets.bound")

                Button("Present the tabs") { presented = true }
                    .accessibilityIdentifier("sheets.tabs")
                    .alignment(horizontal: .center)
                    .sheet(isPresented: $presented) {
                        MailSheet(said: $said, bound: bound)
                    }

                Text(said)
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }

        /// A mailbox's tabs in a sheet, each a stack.
        private struct MailSheet: View {
            enum Tab: Hashable, CaseIterable { case inbox, drafts }

            @Binding var said: String
            let bound: Bool
            @State private var tab: Tab = .inbox
            @State private var offered = Tab.allCases
            @State private var inbox: [Int] = []
            @State private var drafts: [Int] = []

            var body: some View {
                if bound {
                    tabs.selection($tab)
                        // Heard after the tab the user chose is written: never for one the code selects.
                        .onSelectionChanged { said = "Opened the \(tab) tab." }
                } else {
                    // Unbound, the tab view keeps the tab the user chose itself - swapped too.
                    tabs.onSelectionChanged { said = "Opened another tab." }
                }
            }

            private var tabs: TabView<Tab> {
                TabView(offered) { tab in
                    switch tab {
                    case .inbox:
                        NavigationStack($inbox) {
                            page("Inbox", path: $inbox)
                                .toolbar {
                                    Button("Refresh") { said = "Refreshed the inbox." }
                                        .id("tabs.refresh")
                                }
                        } destination: { number in
                            Text("Message \(number)").padding(24).galleryPage("Message \(number)")
                        }
                        .pageTitle("Inbox")
                        .pageIcon("tab_pages.png")

                    case .drafts:
                        NavigationStack($drafts) {
                            page("Drafts", path: $drafts)
                                .toolbar {
                                    ToolbarGroup {
                                        Button {
                                            said = "Started a draft."
                                        } label: {
                                            Label("New", icon: "menu_duplicate.png")
                                        }
                                            .id("tabs.new")
                                        Button("Send all") { said = "Sent every draft." }
                                            .id("tabs.send")
                                    }
                                }
                        } destination: { number in
                            Text("Draft \(number)").padding(24).galleryPage("Draft \(number)")
                        }
                        .pageTitle("Drafts")
                        .pageIcon("tab_code.png")
                    }
                }
            }

            private func closeOrOpenDrafts() {
                if let index = offered.firstIndex(of: .drafts) { offered.remove(at: index) } else { offered.append(.drafts) }
            }

            /// A tab's first page: its name, a button pushing a page onto its stack and one closing or opening Drafts.
            private func page(_ name: String, path: Binding<[Int]>) -> some View {
                VStack {
                    Text(said)
                    if bound { Text("The selection holds \(tab).") }
                    Button("Push a page") { path.wrappedValue.append(path.wrappedValue.count + 1) }
                        .accessibilityIdentifier("tabs.push.\(name.lowercased())")
                    // Closed while it shows, Drafts leaves Inbox shown and the selection follows: nobody chose a tab, so
                    // `onSelectionChanged` stays silent.
                    Button(offered.contains(.drafts) ? "Close Drafts" : "Open Drafts", action: closeOrOpenDrafts)
                        .accessibilityIdentifier("tabs.drafts.\(name.lowercased())")
                    // Moved, the tab shown stays shown at its new place.
                    Button("Swap the tabs") { offered.reverse() }
                        .accessibilityIdentifier("tabs.swap.\(name.lowercased())")
                }
                .spacing(16)
                .padding(24)
                .galleryPage(name)
            }
        }
        """#,
        "TabsSample": #"""
        // Sources/Samples/Navigation/TabsSample.swift
        let nav: Navigation

        var body: some View {
            VStack {
                Button("Open the tabs") { nav.open(.tabs) }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "TapSample": #"""
        // Sources/Samples/Gestures/TapSample.swift
        @State private var taps = 0

        var body: some View {
            VStack {
                // The count is read here, so every tap builds this closure.
                DebugInfoLabel()

                ZStack {
                    Text("Tap anywhere on this box")
                        .font(.size(15))
                        .padding(24)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .onTapped { taps += 1 }

                ZStack {
                    Text("Double-tap this one to reset")
                        .font(.size(15))
                        .padding(24)
                        .textAlignment(horizontal: .center)
                }
                .style(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(10))
                .onTapped(count: 2) { taps = 0 }

                Text("Tapped \(taps) time(s)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "TaskSleepSample": #"""
        // Sources/Samples/DateTime/TaskSleepSample.swift
        /// Whole seconds left. The interface reads this, so writing it is the whole
        /// of "tick".
        @State private var remaining = 0

        /// The countdown this run started from, for the bar's fraction.
        @State private var total = 30

        @State private var running = false

        var body: some View {
            VStack {
                // The countdown is read here, so every step builds this closure.
                DebugInfoLabel()

                Text("\(remaining)")
                    .font(.size(64).weight(.bold))
                    .textColor(remaining == 0 ? Palette.subtle : Palette.accent)
                    .textAlignment(horizontal: .center)

                ProgressBar(total == 0 ? 0 : Double(remaining) / Double(total))
                    .tint(Palette.accent)

                HStack {
                    // A press while the loop runs cancels it - Stop, or Start
                    // straight after Reset - so no two loops count together.
                    Button(running ? "Stop" : "Start", policy: .cancelPrevious) {
                        if running {
                            running = false
                            return
                        }

                        if remaining == 0 { remaining = total }

                        running = true

                        // Plain Swift concurrency, on every platform: when the
                        // sleep comes due, the action resumes on `MainActor` -
                        // the thread the host draws on - with no `Timer`
                        // anywhere.
                        while running && remaining > 0 {
                            try await Task.sleep(for: .seconds(1))

                            guard running else { return }

                            remaining -= 1
                        }

                        running = false
                    }

                    Button("Reset") {
                        running = false
                        remaining = total
                    }
                }
                .spacing(10)
                .alignment(horizontal: .center)

                HStack {
                    ForEach([10, 30, 60]) { length in
                        Button("\(length)s") {
                            running = false
                            total = length
                            remaining = length
                        }
                    }
                }
                .spacing(8)
                .alignment(horizontal: .center)
            }
            .spacing(12)
            .onDestroying { running = false }
        }
        """#,
        "TemperatureReading": #"""
        // Sources/Samples/Shapes/CanvasAnimationSample.swift
        @State private var warm = false

        var body: some View {
            let target = warm ? 24.0 : 6.0
            VStack {
                Canvas(value: target) { size, degrees in
                    Draw.textColor(Palette.text)
                    Draw.fontSize(42)
                    Draw.text("\(Int(degrees.rounded()))°", x: 0, y: 0, width: size.width, height: size.height,
                              horizontalAlignment: .center, verticalAlignment: .center)
                }
                .height(72)
                .accessibilityLabel("Temperature")
                .accessibilityValue("\(Int(target)) degrees")
                .motionLaw(.eased(.milliseconds(650), curve: .sineInOut))

                if let series = MotionVector<3>(warm ? [14, 24, 18] : [2, 6, 4]) {
                    Canvas(value: series) { size, shown in
                        let step = size.width / 3
                        Draw.fillColor(Palette.accent)
                        for (i, value) in shown.values.enumerated() {
                            let height = size.height * value / 24
                            Draw.fillRectangle(x: (Double(i) + 0.05) * step, y: size.height - height,
                                               width: 0.9 * step, height: height)
                        }
                    }
                    .height(80)
                    .motionLaw(.eased(.milliseconds(650), curve: .sineInOut))
                }
                Button("Other day") { warm.toggle() }
            }
            .spacing(8)
        }
        """#,
        "TextEditorSample": #"""
        // Sources/Samples/Text/TextEditorSample.swift
        @State private var draft = ""

        var body: some View {
            VStack {
                // The count of characters below reads `draft`, so every keystroke
                // builds this closure; the two editors are handed the state.
                DebugInfoLabel()

                // The same text in both editors, so typing in either moves the
                // other - and only the right one grows with it.
                Grid {
                    VStack {
                        Text("a stated height")
                            .font(.size(12))
                            .textColor(Palette.subtle)

                        TextEditor($draft)
                            .accessibilityIdentifier("editor.notes")
                            .accessibilityLabel("Notes")
                            .placeholder("Anything worth remembering")
                            .height(110)
                    }
                    .spacing(4)

                    VStack {
                        Text(".growsWithText(true)")
                            .font(.size(12))
                            .textColor(Palette.subtle)

                        TextEditor($draft)
                            .accessibilityIdentifier("editor.notes.growsWithText")
                            .accessibilityLabel("Notes, sized by the text")
                            .placeholder("The same text, sized by it")
                            .growsWithText(true)
                    }
                    .spacing(4)
                    .alignment(vertical: .top)
                    .gridColumn(1)
                }
                .columns(.fill, .fill)
                .columnSpacing(12)

                Text(draft.isEmpty ? "nothing written yet" : "\(draft.count) character(s)")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                Button("Clear") { draft = "" }
                    .alignment(horizontal: .center)
                    .isEnabled(!draft.isEmpty)
            }
            .spacing(12)
        }
        """#,
        "TextFieldSample": #"""
        // Sources/Samples/Text/TextFieldSample.swift
        @State private var name = ""
        @State private var editing = false
        @State private var code = ""
        @State private var selection = TextSelection()
        @State private var userSelections = 0
        @State private var email = ""
        @State private var done = 0
        @State private var hidden = true
        @State private var password = ""
        @State private var user = ""
        @State private var newPassword = ""
        @State private var signInCode = ""
        @State private var outlined = ""

        var body: some View {
            VStack {
                // The greeting below reads `name` and the words under the serial
                // number read its selection, so a keystroke in the name or a caret
                // moved in the number builds this closure; the fields read
                // nothing - they are handed the state - and typing an address or a
                // password builds nothing at all.
                DebugInfoLabel()

                TextField($name)
                    .accessibilityIdentifier("entry.name")
                    .accessibilityLabel("Name")
                    .placeholder("Type your name")
                    .showsClearButton(true)
                    .isFocused(into: $editing)

                Text(name.isEmpty ? "Hello, stranger" : "Hello, \(name)!")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                Text(editing ? "the field has the focus" : "the field does not have the focus")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                Text("return pressed \(done)x")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                // A field for something that is not prose: the platform's
                // underline and its next-word guesses only get in the way, every
                // letter typed stands in capitals, as a serial number's do, and
                // its selection is a state: the field shows the one written and
                // writes back the one its user makes.
                TextField($code)
                    .accessibilityIdentifier("entry.code")
                    .accessibilityLabel("Serial number")
                    .placeholder("a serial number")
                    .textCase(.uppercase)
                    .isSpellCheckEnabled(false)
                    .isTextPredictionEnabled(false)
                    .selection($selection)
                    .onSelectionChanged { _ in userSelections += 1 }

                Text("\(selection.count) selected from \(selection.start) · \(userSelections) user changes")
                    .accessibilityIdentifier("entry.selection")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)

                // A count past the words' end is held to them: `.max` selects
                // the lot, and a start at their end puts the caret after them.
                Button(selection.count == 0 ? "Select the lot" : "Clear the selection", action: selectOrClear)
                    .alignment(horizontal: .center)

                TextField("read only")
                    .accessibilityIdentifier("entry.readOnly")
                    .accessibilityLabel("A field that cannot be typed in")
                    .isReadOnly(true)

                TextField($password)
                    .accessibilityIdentifier("entry.password")
                    .accessibilityLabel("Password")
                    .placeholder("a password")
                    .isPassword(hidden)
                    .submitLabel(.done)

                Toggle("Hidden", isOn: $hidden).kind(.switch)
                    .accessibilityIdentifier("entry.hidden")
                    .alignment(horizontal: .center)

                // The keyboard the platform brings up, a cap on the length, and
                // what the return key does when it is pressed.
                TextField($email)
                    .accessibilityIdentifier("entry.email")
                    .accessibilityLabel("Email address")
                    .placeholder("an address, capped at 20")
                    .inputPurpose(.email)
                    .maximumLength(20)
                    .onSubmitted { done += 1 }

                // Signing in: what each field holds is what the platform fills
                // it in with - a name it keeps, a strong password it makes and
                // keeps, a code it received.
                TextField($user)
                    .accessibilityIdentifier("entry.username")
                    .accessibilityLabel("User name")
                    .placeholder("a user name")
                    .inputPurpose(.username)

                TextField($newPassword)
                    .accessibilityIdentifier("entry.newPassword")
                    .accessibilityLabel("New password")
                    .placeholder("a new password")
                    .isPassword(true)
                    .inputPurpose(.newPassword)

                TextField($signInCode)
                    .accessibilityIdentifier("entry.signInCode")
                    .accessibilityLabel("Sign-in code")
                    .placeholder("a code sent to you")
                    .inputPurpose(.oneTimeCode)

                // An outline of the application's own, in place of the
                // platform's frame, and the shape the field stands in.
                TextField($outlined)
                    .accessibilityIdentifier("entry.outlined")
                    .accessibilityLabel("Outlined")
                    .placeholder("an outlined capsule")
                    .stroke(Palette.accent)
                    .lineWidth(1.5)
                    .shape(.capsule)
            }
            .spacing(12)
        }

        private func selectOrClear() {
            selection = selection.count == 0 ? TextSelection(start: 0, count: code.count) : TextSelection(start: code.count)
        }
        """#,
        "TextSample": #"""
        // Sources/Samples/Text/TextSample.swift
        @State private var box = HorizontalAlignment.end
        @State private var across = TextAlignment.start
        @State private var down = VerticalTextAlignment.center
        @State private var rightToLeft = false

        static let boxPlaces: [HorizontalAlignment] = [.start, .center, .end]
        static let acrossPlaces: [TextAlignment] = [.start, .center, .end]
        static let downPlaces: [VerticalTextAlignment] = [.top, .center, .bottom]

        var body: some View {
            VStack {
                Text("Plain")
                    .font(.size(16))

                Text("Bold")
                    .font(.size(16).weight(.bold))

                Text("Italic, and colored")
                    .font(.size(16).attributes(.italic))
                    .textColor(Palette.accent)

                Text("Underlined and struck through")
                    .font(.size(16))
                    .textDecorations([.underline, .strikethrough])

                Text("Centered, with room around it")
                    .font(.size(16))
                    .textAlignment(horizontal: .center)
                    .padding(8)

                Text("A long line that has nowhere left to go, so it is cut short with an ellipsis")
                    .font(.size(16))
                    .lineBreak(.tailTruncation)
                    .maximumLines(1)

                Text("Held to two lines, words that wrap end the second with an ellipsis where they go on past it")
                    .font(.size(16))
                    .maximumLines(2)
                    .width(260)
                    .alignment(horizontal: .start)

                Text("Letters spaced out")
                    .font(.size(16))
                    .letterSpacing(3)

                // The height of a line as a MULTIPLE of the font's own: the same
                // two lines packed tight, then opened out.
                HStack {
                    Text("Two lines,\nlineHeight 0.8")
                        .font(.size(16))
                        .lineHeight(0.8)

                    Text("Two lines,\nlineHeight 2")
                        .font(.size(16))
                        .lineHeight(2)
                }
                .spacing(16)

                // One string in mixed case, drawn twice. The case is the DRAWING;
                // the text stays as it was written.
                Text("One string, drawn in Two Ways")
                    .font(.size(16))
                    .textCase(.uppercase)

                Text("One string, drawn in Two Ways")
                    .font(.size(16))
                    .textCase(.lowercase)

                // Text follows the system's text-size setting unless a label says
                // it does not.
                Text("Grows with the system text size")
                    .font(.size(16))

                Text("Stays at 16 whatever the system says")
                    .font(.size(16))
                    .isFontAutoScalingEnabled(false)

                SectionTitle("Where the letters sit")

                // The row places the box; the box places its letters. Moving one
                // leaves the other where it was.
                VStack {
                    Text("Draft")
                        .font(.size(16))
                        .background(Palette.accent.opacity(0.15))
                        .width(200)
                        .height(80)
                        .alignment(horizontal: $box)
                        .textAlignment(horizontal: $across, vertical: $down)
                }
                .layoutDirection(rightToLeft ? .rightToLeft : .inherited)

                HStack {
                    Text("Box")
                        .width(64)
                    Picker(Self.boxPlaces, selection: $box) { "\($0)".titled }
                        .accessibilityLabel("Box")
                        .kind(.segmented)
                }
                .spacing(8)

                HStack {
                    Text("Across")
                        .width(64)
                    Picker(Self.acrossPlaces, selection: $across) { "\($0)".titled }
                        .accessibilityLabel("Letters across")
                        .kind(.segmented)
                }
                .spacing(8)

                HStack {
                    Text("Down")
                        .width(64)
                    Picker(Self.downPlaces, selection: $down) { "\($0)".titled }
                        .accessibilityLabel("Letters down")
                        .kind(.segmented)
                }
                .spacing(8)

                SwitchRow("Right to left", $rightToLeft)
            }
            .spacing(10)
        }
        """#,
        "TextSpanSample": #"""
        // Sources/Samples/Text/TextSpanSample.swift
        @State private var highlighted = 1

        /// The words of the pin line's second run, which the run reads itself.
        @State private var second = "📌"

        /// Whether the pin line shows its second run.
        @State private var showsSecond = true

        /// The line one word of which is colored - the word the button moves.
        private let words = ["A", "Text", "has", "one", "TextColor"]

        var body: some View {
            VStack {
                // `highlighted` is read here, so moving the highlight builds this
                // closure.
                DebugInfoLabel()

                // Three colors in one line, which is what runs are FOR: a label
                // has one `textColor`, so this is the only way.
                Text {
                        TextSpan("let ").textColor(Palette.brand)
                        TextSpan("counter").textColor(Palette.accent)
                        TextSpan(" = 0")
                    }
                    .font(.monospaced.size(17))

                Text {
                        TextSpan("Sold ")
                            .font(.size(17))
                            .textColor(Palette.text)

                        TextSpan("out")
                            .font(.size(17).weight(.bold))
                            .textColor(Palette.onAccent)
                            .background(Palette.accent)
                    }

                Text {
                        words.enumerated().map { index, word in
                            TextSpan(word + " ")
                                .font(.size(17))
                                .textColor(index == highlighted ? Palette.accent : Palette.text)
                                .font(.weight(index == highlighted ? .bold : .regular))
                        }
                    }

                Button("Move the highlight") { highlighted = (highlighted + 1) % words.count }

                // Two runs of the same words, each its own look. The second
                // reads its words from `second` itself, so changing them builds
                // nothing here; `showsSecond` is read here, so the switch does.
                Text {
                        TextSpan("📌").textColor(Palette.brand)
                        if showsSecond {
                            TextSpan($second)
                                .font(.weight(.bold))
                                .textColor(Palette.accent)
                        }
                        TextSpan(" pinned")
                    }
                    .font(.size(17))

                Button("Change the second run") { second = second == "📌" ? "e\u{301}📌" : "📌" }

                Toggle("The second run", isOn: $showsSecond).kind(.switch)
                    .accessibilityIdentifier("textSpan.second")

                // A run takes what its label wears unless it says otherwise:
                // no decorations and no letter spacing, said, stand against the
                // label's underline and spacing.
                Text {
                    TextSpan("spaced and underlined, ")
                    TextSpan("then plain")
                        .textDecorations([])
                        .letterSpacing(0)
                }
                .textDecorations(.underline)
                .letterSpacing(3)

            }
            .spacing(12)
        }
        """#,
        "TickerSample": #"""
        // Sources/Samples/DateTime/TickerSample.swift
        /// `@State` keeps the instance across renders; a tick asks for the render
        /// itself, naming the ticker - so the views that read it are rebuilt and
        /// the rest of the tree is left alone. Nothing here subscribes to anything.
        @State private var ticker = Ticker(every: .seconds(1), limit: 30)

        var body: some View {
            VStack {
                // The tick is read here, so every second builds this closure -
                // which is what a clock costs when its digits are described.
                DebugInfoLabel()

                Text("\((ticker.limit ?? 0) - ticker.ticks)")
                    .font(.size(64).weight(.bold))
                    .textColor(ticker.isFinished ? Palette.subtle : Palette.accent)
                    .textAlignment(horizontal: .center)

                ProgressBar(remaining)
                    .tint(Palette.accent)

                HStack {
                    Button(ticker.isRunning ? "Stop" : "Start") { ticker.isRunning ? ticker.stop() : ticker.start() }

                    Button("Reset") { ticker.reset() }
                }
                .spacing(10)
                .alignment(horizontal: .center)

                HStack {
                    ForEach([10, 30, 60]) { length in
                        Button("\(length)s") {
                            ticker.reset()
                            ticker.limit = length
                        }
                    }
                }
                .spacing(8)
                .alignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// How much of the countdown is left, as a fraction for the bar.
        private var remaining: Double {
            let total = ticker.limit ?? 0

            return total == 0 ? 0 : Double(total - ticker.ticks) / Double(total)
        }
        """#,
        "TimePickerSample": #"""
        // Sources/Samples/DateTime/TimePickerSample.swift
        @State private var alarm = LocalTime(hour: 7, minute: 30)
        @State private var picks = 0

        var body: some View {
            VStack {
                // `alarm` is printed below, so picking a time builds this closure;
                // the picker itself is handed the state.
                DebugInfoLabel()

                TimePicker($alarm)
                    .accessibilityIdentifier("timePicker.alarm")
                    .accessibilityLabel("Alarm")
                    .format(.short)

                Text("Alarm at \(alarm.text)")
                    .font(.size(17))
                    .textAlignment(horizontal: .center)

                HStack {
                    Button("Morning") { alarm = LocalTime(hour: 7, minute: 30) }

                    Button("Lunch") { alarm = LocalTime(hour: 12, minute: 0) }

                    Button("Evening") { alarm = LocalTime(hour: 21, minute: 5) }
                }
                .spacing(10)
                .wraps(true)
                .alignment(horizontal: .center)

                SectionTitle("One-way, written back by hand")

                // The same time, one-way: the plain value is what puts it in the
                // field, and the write back is by hand.
                TimePicker(alarm)
                    .accessibilityIdentifier("timePicker.alarm.oneWay")
                    .accessibilityLabel("Alarm, written back by hand")
                    .format(.short)
                    .onTimeChanged { time in
                        alarm = time
                        picks += 1
                    }

                Text(picks == 0
                    ? "onTimeChanged has not fired"
                    : "onTimeChanged: \(alarm.text), \(picks) so far")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "ToggleSample": #"""
        // Sources/Samples/BasicInput/ToggleSample.swift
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

        /// What is ticked, in the order the boxes are drawn.
        private var chosen: [String] {
            ["Cheese", "Bacon", "Egg"].enumerated().filter { extras[$0.offset] }.map { $0.element }
        }
        """#,
        "ToolbarLayerPage": #"""
        // Sources/Samples/Navigation/ToolbarLayerPage.swift
        /// A page the toolbar's layers push: its own actions on the bar while it is shown, and a way one page deeper.
        ///
        /// Its actions stand nearer the title than the gallery's, which keep their place at the edge; going back takes them
        /// away with the page, and the bar stands as it stood before the push.
        struct ToolbarLayerPage: View {

            /// How deep it stands, from 1.
            let depth: Int

            /// The stack this page is on, which "Deeper" pushes onto.
            @Binding var path: [Route]

            /// How many times this page's Share was pressed.
            @State private var shared = 0

            var body: some View {
                VStack {
                    Text("Layer \(depth)")
                        .font(.size(28).weight(.bold))

                    Text("Shared \(shared) time(s)")
                        .font(.size(14))
                        .textColor(Palette.subtle)

                    Text("Go back and this page's actions leave with it.")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                }
                .spacing(12)
                .padding(24)
                .toolbar {
                    ToolbarGroup {
                        Button("Share") { shared += 1 }
                            .id("layer.share")
                            .accessibilityIdentifier("layer.share")

                        Button("Deeper") { path.append(.layer(depth + 1)) }
                            .id("layer.deeper")
                            .accessibilityIdentifier("layer.deeper")
                    }
                }
                .galleryPage("Layer \(depth)")
            }
        }
        """#,
        "ToolbarLayersSample": #"""
        // Sources/Samples/Navigation/ToolbarLayersSample.swift
        /// Where the gallery is: the button pushes a page onto its stack.
        let nav: Navigation

        /// How many times this page's own Refresh was pressed.
        @State private var refreshed = 0

        var body: some View {
            VStack {
                DebugInfoLabel()

                Text("Refreshed \(refreshed) time(s)")
                    .font(.size(17))

                Text("Open a page, look at the bar, then go back.")
                    .font(.size(12))
                    .textColor(Palette.subtle)

                Button("Open a page with its own actions") { nav.push(.layer(1)) }
                    .accessibilityIdentifier("layers.open")
            }
            .spacing(12)
            .toolbar {
                Button("Refresh") { refreshed += 1 }
                    .id("layers.refresh")
                    .accessibilityIdentifier("layers.refresh")
            }
        }
        """#,
        "ToolbarSample": #"""
        // Sources/Samples/Navigation/ToolbarSample.swift
        /// Where the gallery is: this sample stands every sample page's title at
        /// the bar's start.
        let nav: Navigation

        @State private var saved = 0
        @State private var recent = ["notes.txt", "budget.csv"]

        /// How many files Add has made, so each gets a name of its own - a menu
        /// row is identified by the file it names, and two rows may not claim the
        /// same identity.
        @State private var added = 0

        /// Whether the sample's group stands after the gallery's, by its order.
        @State private var afterGallery = false

        /// Whether the sample's group stands at the bar's start.
        @State private var atStart = false

        /// Whether the sample's group stands in the sidebar's part of the bar.
        @State private var overSidebar = false

        /// Whether the sample's group hides with the sidebar rather than move to
        /// the detail's start.
        @State private var hidesWithSidebar = false

        /// Whether Add shows its words beside its picture on the bar.
        @State private var addWords = false

        /// Whether the page is a favorite: a setting on the bar and in the File
        /// menu, one state for both.
        @State private var favorite = false
        // The size the page is shown at, chosen on the bar.
        @State private var zoom = 100

        /// Whether Save's menu opens on a long press of the button rather than from an
        /// arrow of its own.
        @State private var saveMenuOnLongPress = false

        /// Whether Sort shows the arrow saying its click opens a menu.
        @State private var sortArrow = true

        /// Whether Sort stands in a group of its own rather than alone.
        @State private var groupOfOne = false

        /// Whether the branch declaring the actions is disabled.
        @State private var locked = false

        /// Whether Clear stands behind More.
        @State private var offersClear = true

        /// Whether the page shows the bar at its foot.
        @State private var atFoot = true

        /// The words typed for the foot's bar, which shows them as they change.
        @State private var footWords = "Ready"
        @State private var roomAtFoot = false
        @State private var statusIcon = true

        var body: some View {
            VStack {
                VStack {
                    // The counts are read here, so every toolbar item that acts
                    // builds this closure.
                    DebugInfoLabel()

                    Text("Saved \(saved) time(s)")
                        .font(.size(17))

                    Text(recent.isEmpty ? "No recent files" : recent.joined(separator: ", "))
                        .font(.size(13))
                        .textColor(Palette.subtle)

                    Text(favorite ? "A favorite" : "Not a favorite")
                        .font(.size(13))
                        .textColor(Palette.subtle)

                    Text("Press Save, Add and the star; Sort and Save's arrow open menus; More holds two sections.")
                        .font(.size(12))
                        .textColor(Palette.subtle)

                    SectionTitle("Where the actions stand")

                    switchRow($afterGallery, "After the gallery's actions", id: "toolbar.afterGallery")
                    switchRow($atStart, "At the start", id: "toolbar.atStart")
                    switchRow($overSidebar, "Over the sidebar", id: "toolbar.overSidebar")
                    switchRow($hidesWithSidebar, "Hidden with the sidebar", id: "toolbar.hidesWithSidebar")

                    SectionTitle("Where the title stands")

                    switchRow(nav.$titleAtStart, "Title at the start", id: "toolbar.titleAtStart")

                    SectionTitle("A picture and its words")

                    switchRow($addWords, "Add's words beside its picture", id: "toolbar.addWords")

                    SectionTitle("A button's menu")

                    switchRow($saveMenuOnLongPress, "Save's menu on a long press", id: "toolbar.saveHeld")
                    switchRow($sortArrow, "Sort's arrow", id: "toolbar.sortArrow")

                    SectionTitle("A group of one")

                    switchRow($groupOfOne, "Sort in a group of its own", id: "toolbar.groupOfOne")
                    switchRow($offersClear, "Clear behind More", id: "toolbar.offersClear")

                    SectionTitle("At the page's foot")

                    switchRow($atFoot, "The bar at the foot", id: "toolbar.atFoot")
                    switchRow($statusIcon, "Show the status icon", id: "toolbar.statusIcon")
                    switchRow($roomAtFoot, "Room at the foot", id: "toolbar.roomAtFoot")

                    TextField($footWords)
                        .accessibilityIdentifier("toolbar.footWords")
                        .accessibilityLabel("Words on the foot's bar")
                        .placeholder("Words on the foot's bar")
                }
                .spacing(12)
                // The page's actions, declared where their state lives: they follow
                // it as the body builds - `saved` decides whether Clear can be pressed,
                // `recent` whether Duplicate and Forget last can, `addWords` Add's
                // words, the four switches where Save and Add's group stands,
                // `groupOfOne` whether Sort stands in a group of its own.
                .toolbar {
                    ToolbarGroup {
                        // Its click its own, its menu apart: from an arrow of its
                        // own, or held - its context menu.
                        let save = Button("Save") { saved += 1 }.id("save")
                        let saveCopy = Button("Save a copy", action: saveACopy).id("saveCopy")
                        if saveMenuOnLongPress {
                            save.contextMenu { saveCopy }
                        } else {
                            save.menu { saveCopy }
                        }

                        // A picture alone, unless it asks for its words beside it.
                        Button(action: add) { Label("Add", icon: "menu_duplicate.png") }
                            .id("add")
                        .shows(addWords ? .textAndIcon : .automatic)
                    }
                    .placement(overSidebar ? .sidebar : nil, at: atStart ? .start : .end, order: afterGallery ? 1 : 0)
                    .hidesWithSidebar(hidesWithSidebar)

                    // Alone, or the one item of a group its author declared.
                    if groupOfOne {
                        ToolbarGroup { sort }
                    } else {
                        sort
                    }

                    // A setting: on and off, its filled star while on.
                    Toggle(isOn: $favorite) { Label("Favorite", icon: favorite ? "menu_star_on.png" : "menu_star.png") }
                        .id("favorite")

                    // A choice: the bar's button says the size chosen, its menu
                    // the sizes, the chosen one checked.
                    Picker([50, 100, 200], selection: $zoom) { "\($0)%" }
                        .id("zoom")

                    // Behind More, each group a section of its menu: these two
                    // together, the link and Clear apart.
                    overflowCommands()
                }
                // The bar at the page's foot, by the same rules: words nobody
                // chooses at its start, an action at its end - its click its own,
                // its menu apart, a submenu in it - and its overflow; a desktop
                // stands its buttons bare there.
                .toolbar(.bottom) {
                    if atFoot {
                        // The two forms use the toolbarLabel and toolbarText roles in AppStyles.
                        if statusIcon {
                            Label($footWords, icon: "menu_duplicate.png")
                                .id("foot.words")
                                .placement(at: .start)
                        } else {
                            Text($footWords)
                                .id("foot.words")
                                .placement(at: .start)
                        }

                        // Clear, then the bar's room, which stands Save at the
                        // far end - where the platform's bar keeps room among
                        // its items.
                        if roomAtFoot {
                            Button("Clear") { saved = 0 }
                                .id("foot.clear")

                            Spacer()
                        }

                        footSave

                        // In the bar's overflow, its menu a submenu there.
                        Menu("Export") {
                            Button("As text") { export(as: "txt") }
                                .id("foot.export.text")

                            Button("As PDF") { export(as: "pdf") }
                                .id("foot.export.pdf")
                        }
                        .id("foot.export")
                        .placement(at: .overflow)
                    }
                }
                // The desktop File menu, declared the same way: Save, a line, and
                // the recent files following the state.
                .menuBar {
                    Menu("File") {
                        Button("Save") { saved += 1 }
                            .id("save")

                        // The menu's own line, parting Save from what follows.
                        Separator()

                        // The bar's setting again, checked as the state is.
                        Toggle(isOn: $favorite) { Label("Favorite", icon: favorite ? "menu_star_on.png" : "menu_star.png") }
                            .id("favorite")

                        Menu("Recent") {
                            recent.map { file in
                                Button(file) { recent.removeAll { $0 == file } }
                                    .id(file)
                            }

                            // A line with an id: the files before it come and go.
                            Separator()
                                .id("recent.line")

                            Button("Forget all") { recent.removeAll() }
                                .id("recent.forgetAll")
                        }
                        .id("recent")
                        .isEnabled(!recent.isEmpty)
                    }
                    .joins(.file)
                }
                // Locked, the branch takes no input: its switches, and the
                // actions and menu items declared on it, dimmed with it.
                .isEnabled(!locked)

                SectionTitle("Out of reach")

                switchRow($locked, "Lock the switches and actions above", id: "toolbar.locked")
            }
            .spacing(12)
        }

        @ToolbarGroupBuilder private func recentCommands() -> ToolbarGroupContent {
            Button("Duplicate", action: duplicate)
                .id("duplicate")
                .isEnabled(!recent.isEmpty)
            Button("Forget last") { recent.removeLast() }
                .id("forgetLast")
                .isEnabled(!recent.isEmpty)
        }

        @ToolbarBuilder private func overflowCommands() -> ToolbarContent {
            ToolbarGroup {
                recentCommands()
            }
            .placement(at: .overflow)
            // A link given its place: the command opening its address in
            // the browser.
            Link("StateUI on the Web", address: "https://stateui.dev")
                .id("web")
                .placement(at: .overflow)
            Button("Clear") { saved = 0 }
                .id("clear")
                .placement(at: .overflow)
                .role(.destructive)
                .isEnabled(saved > 0)
                // Shown as the switch below says, the bar described
                // again alone.
                .isVisible($offersClear)
            // Words behind More: an entry nobody chooses.
            Text("Saved \(saved) time(s)")
                .id("savedCount")
                .placement(at: .overflow)
        }

        /// Sort opens its menu on a click.
        private var sort: Menu {
            Menu("Sort") {
                Button("A to Z") { recent.sort() }.id("sort.up")
                Button("Z to A") { recent.sort(by: >) }.id("sort.down")
            }
            .id("sort")
            .showsMenuArrow(sortArrow)
        }

        /// The foot's Save: its click its own, its menu apart, a submenu in it.
        private var footSave: Button {
            Button("Save") { saved += 1 }
                .id("foot.save")
                .menu {
                    Button("Save a copy") { saved += 1 }
                        .id("foot.save.copy")

                    Menu("Save as") {
                        Button("Text") { saved += 1 }
                            .id("foot.save.text")

                        Button("PDF") { saved += 1 }
                            .id("foot.save.pdf")
                    }
                }
        }

        private func saveACopy() {
            saved += 1
            added += 1
            recent.append("copy\(added).txt")
        }

        private func add() {
            added += 1
            recent.append("file\(added).txt")
        }

        private func duplicate() {
            added += 1
            recent.append("copy\(added).txt")
        }

        private func export(as kind: String) {
            added += 1
            recent.append("export\(added).\(kind)")
        }

        /// A switch and what it says, told apart for scripts by `id`.
        private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
            Toggle(words, isOn: value).kind(.switch)
                .accessibilityIdentifier(id)
        }
        """#,
        "ToolbarViewSample": #"""
        // Sources/Samples/Navigation/ToolbarViewSample.swift
        @Environment(\.device) private var device
        @State private var list = "Milk, eggs"
        @State private var locked = false
        @State private var tools = true
        @State private var look = BarItemLook.automatic

        // The looks this platform gives a bar's items: the platform's own first.
        private var looks: [BarItemLook] {
            [.automatic, .plain, .glass, .rounded].filter {
                $0 == .automatic || device.honors(BarElementContract.barItemLook, on: ToolbarContract.self, value: $0)
            }
        }

        var body: some View {
            VStack {
                Text("Add bread, lock the list, clear it from More, turn the tools off.")
                    .font(.size(14))

                // The items' look, where the platform gives a bar more than its own.
                if looks.count > 1 {
                    Picker(looks, selection: $look) { Self.name(of: $0) }
                        .kind(.segmented)
                        .accessibilityIdentifier("toolbarView.look")
                }

                Toggle("Tools", isOn: $tools).kind(.switch)
                    .accessibilityIdentifier("toolbarView.tools")

                // The list's own bar, as wide as its room. What a page's bar holds stands on it the same way: a
                // button at its start, a setting, an action behind More.
                Toolbar {
                    if tools {
                        Button("Add bread", action: add)
                            .isEnabled(!locked)
                            .placement(at: .start)
                        Toggle("Lock", isOn: $locked)
                        Button("Clear", action: clear)
                            .isEnabled(!locked)
                            .placement(at: .overflow)
                            .role(.destructive)
                    }
                }
                .accessibilityIdentifier("toolbarView.bar")
                .barItemLook(look)

                Text(list.isEmpty ? "Nothing to buy" : list)
                    .accessibilityIdentifier("toolbarView.list")
                    .font(.size(17))

                Text(locked ? "Locked" : "Open")
                    .font(.size(13))
                    .textColor(Palette.subtle)
            }
            .spacing(16)
        }

        private static func name(of look: BarItemLook) -> String {
            switch look {
            case .automatic: "Automatic"
            case .plain: "Plain"
            case .glass: "Glass"
            case .rounded: "Rounded"
            }
        }

        private func add() {
            list += list.isEmpty ? "bread" : ", bread"
        }

        private func clear() {
            list = ""
        }
        """#,
        "TooltipSample": #"""
        // Sources/Samples/BasicInput/TooltipSample.swift
        @State private var detailed = false

        var body: some View {
            VStack {
                Text("Rest the pointer on a button or on the swatch.")
                    .font(.size(14))

                HStack {
                    // A button that is only a picture says what it does
                    // to the eye under the pointer.
                    Button {} label: {
                        Label("Media", icon: "nav_media.png")
                    }
                    .shows(.iconOnly)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(48)
                    .height(48)
                    .padding(10)
                    .tooltip(detailed ? "Opens the pictures, films and sounds" : "Media")

                    Button {} label: {
                        Label("Layout", icon: "nav_layout.png")
                    }
                    .shows(.iconOnly)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(48)
                    .height(48)
                    .padding(10)
                    .tooltip(detailed ? "Opens the stacks, grids and placement" : "Layout")

                    // Any view takes one, not only a control.
                    Rectangle()
                        .fill(Palette.accent)
                        .width(48)
                        .height(48)
                        .tooltip(detailed ? "The color the gallery marks things with" : "Accent")
                }
                .spacing(12)

                Toggle("Detailed", isOn: $detailed).kind(.switch)
                    .accessibilityIdentifier("tooltip.detailed")
            }
            .spacing(16)
        }
        """#,
        "TouchThroughSample": #"""
        // Sources/Samples/Gestures/TouchThroughSample.swift
        @State private var below = 0
        @State private var child = 0
        @State private var childrenToo = false
        @State private var disabled = false

        var body: some View {
            VStack {
                // Both counts are read here, so a tap on either builds this closure.
                DebugInfoLabel()

                Grid {
                    // Underneath, and still reachable.
                    Rectangle()
                        .fill(Palette.accent)
                        .height(120)
                        .onTapped { below += 1 }

                    // On top, on a faint ground of its own. Its empty area - the
                    // ground included - lets taps through to the box below while the
                    // label inside still answers - or, with "Children too", the whole
                    // of it ignores input, the label included; disabled, the label
                    // still takes a tap and answers none.
                    VStack {
                        // The child wears its own color and its own padding, so
                        // what is the child and what is the empty area around it
                        // can be told apart by eye - and aimed at separately.
                        Text("tap the child")
                            .textColor(Palette.onBrand)
                            .background(Palette.brand)
                            .padding(horizontal: 24, vertical: 12)
                            .alignment(horizontal: .center, vertical: .center)
                            .onTapped { child += 1 }
                    }
                    .padding(16)
                    .background(Palette.raised)
                    .letsInputThrough(!childrenToo)
                    .ignoresInput(childrenToo)
                    .isEnabled(!disabled)
                }

                Text("below \(below)   child \(child)")
                    .font(.size(13))
                    .alignment(horizontal: .center)

                HStack {
                    SwitchRow("Children too", $childrenToo)

                    SwitchRow("Disabled", $disabled)
                }
                .spacing(16)
                .alignment(horizontal: .center)

                Button("Reset") { below = 0; child = 0 }
                    .alignment(horizontal: .center)
            }
            .spacing(12)
        }
        """#,
        "TrafficLight": #"""
        // Sources/Samples/Interop/TrafficLight.swift
        /// What the light can show.
        ///
        /// A closed vocabulary, so it crosses as its member's number. The numbers are
        /// this application's own contract, and every host's control mirrors them.
        public enum TrafficSignal: Int32, CaseIterable, HostRepresentable {
            /// Red.
            case stop = 0

            /// Amber.
            case caution = 1

            /// Green.
            case go = 2
        }

        /// The gallery's own traffic light, declared: its node type, the tier it
        /// wears, and its members, each with its value's type.
        public enum TrafficLightContract: ElementContract {
            public static let nodeType: NodeType = "Gallery.TrafficLight"
            public static let tiers: [any Tier.Type] = [ViewContract.self]

            /// Which lamp is lit.
            public static let signal = ElementProperty<Self, TrafficSignal>("signal")

            /// A lamp was tapped, with its index from the top.
            public static let lampTapped = ElementEvent<Self, Int>("lampTapped")

            public static let members: [any ContractMember] = [signal, lampTapped]
        }

        /// The Swift half of the traffic light: a view whose node its contract makes.
        /// `setValue` writes its property and `onEvent` hears its event; margins,
        /// alignment, opacity and gestures come with `View`.
        public struct TrafficLight: ElementView {
            public var node = Node(contract: TrafficLightContract.self)

            /// A light; `signal(_:)` says which lamp is lit.
            public init() {}

            /// Which lamp is lit.
            public func signal(_ value: TrafficSignal) -> Self {
                setValue(TrafficLightContract.signal, value)
            }

            /// The signal from a state, both ways: the light reads it as it is described, and a lamp the user taps lands
            /// on it.
            public func signal(_ state: Binding<TrafficSignal>) -> Self {
                setValue(TrafficLightContract.signal, whenDescribed: { state.wrappedValue })
                    .onLampTapped { lamp in
                        if let tapped = TrafficSignal(rawValue: Int32(lamp)) { state.wrappedValue = tapped }
                    }
            }

            /// A lamp was tapped, with its index from the top.
            public func onLampTapped(_ handler: @escaping @MainActor (Int) throws -> Void) -> Self {
                onEvent(TrafficLightContract.lampTapped, handler)
            }
        }
        """#,
        "TransformSample": #"""
        // Sources/Samples/Layout/TransformSample.swift
        /// One color per family, so the three rows read apart at a glance rather than
        /// as one long run of identical squares.
        private enum Family {
            /// The two chains that differ only in the ORDER they are written in.
            static let order = Palette.accent

            /// The four ways of turning a view.
            static let turn = Palette.brand

            /// The three ways of resizing one.
            static let size = Color(light: AppColors.amber, dark: AppColors.windowYellow)
        }

        /// Whether the page wears its transforms - one switch over every example,
        /// so throwing it flies the whole page between plain squares and turned,
        /// tipped, grown ones.
        @State private var transformed = true

        var body: some View {
            VStack {
                // ONE SWITCH over every example below. Each transform is written
                // as a choice between itself and none, so throwing it sends the
                // whole page to its turned, grown self and back - and a changed
                // transform TRAVELS, so the boxes fly rather than jump.
                SwitchRow("Transforms", $transformed)

                // A GET IN THESE BRACES, which is what makes THIS row a reader:
                // it is built again on every throw, and its count is what that
                // costs. Each row of boxes below reads the switch in its own
                // braces, so each of them is a reader of its own.
                HStack {
                    Text(transformed ? "every transform on" : "plain squares")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                        .alignment(vertical: .center)

                    DebugInfoLabel()
                }
                .spacing(10)
                .alignment(horizontal: .center)

                // The same two parts in both chains; only the order differs, so
                // the only thing the row shows is that order is what a chain MEANS.
                HStack {
                    piece(
                        box(Family.order)
                            .transform(transformed ? .rotate(45).translate(28, 0) : .identity),
                        "rotate, then move")

                    piece(
                        box(Family.order)
                            .transform(transformed ? .translate(28, 0).rotate(45) : .identity),
                        "move, then rotate")
                }
                .spacing(44)
                .alignment(horizontal: .center)

                HStack {
                    piece(box(Family.turn).rotation(transformed ? 20 : 0), "rotation")
                    piece(box(Family.turn).rotationX(transformed ? 55 : 0), "rotationX")
                    piece(box(Family.turn).rotationY(transformed ? 55 : 0), "rotationY")
                    piece(
                        // Flat, in the plane of the screen.
                        box(Family.turn)
                            .rotation(transformed ? 20 : 0)
                            .pivotX(0)
                            .pivotY(0),
                        "anchor 0,0")
                }
                .spacing(24)
                .alignment(horizontal: .center)

                HStack {
                    piece(box(Family.turn).transform(transformed ? .tilt(55) : .identity), "tilt, flat")
                    piece(box(Family.turn).transform(transformed ? .turn(55) : .identity), "turn, flat")
                }
                .spacing(24)
                .alignment(horizontal: .center)

                // The same square and the same factor three times, so the only
                // thing the row shows is which axis each modifier reaches - and a
                // WIDER GAP than the orange row, because a scaled box is drawn
                // outside its room and would otherwise touch its neighbors.
                HStack {
                    // Drawing only - the room the layout gave it does not change.
                    piece(box(Family.size).scale(transformed ? 1.6 : 1), "scale")
                    piece(box(Family.size).scaleX(transformed ? 1.6 : 1), "scaleX")
                    piece(box(Family.size).scaleY(transformed ? 1.6 : 1), "scaleY")
                }
                .spacing(44)
                .alignment(horizontal: .center)
            }
            .spacing(22)
        }

        /// The square every example transforms - sized here, because a transform
        /// is about what is DRAWN and the room each one gets has to be the same.
        ///
        /// - Parameter color: which family this square belongs to.
        /// - Returns: the square, ready to be transformed.
        private func box(_ color: Color) -> Rectangle {
            Rectangle()
                .fill(color)
                .width(44)
                .height(44)
        }

        /// One piece with its caption, so a row reads as labeled examples rather
        /// than bare boxes. The gap under the box is what a scaled one grows into.
        private func piece<Shown: View>(_ view: Shown, _ caption: String) -> some View {
            VStack {
                view

                Text(caption)
                    .font(.size(11))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(22)
        }
        """#,
        "TransitionSample": #"""
        // Sources/Samples/Animation/TransitionSample.swift
        static let ways = ["Rising", "Growing", "From outside"]

        /// What a note comes from and goes to: faded and lower, faded and
        /// smaller, or wholly out of sight to the right.
        static func effect(_ way: Int) -> TransitionEffect {
            switch way {
            case 1: .opacity.combined(with: .scale(0.6))
            case 2: .outside(.right)
            default: .opacity.combined(with: .translation(y: 24))
            }
        }

        @State private var cards: [Int] = []
        @State private var removed: [Int] = []
        @State private var next = 1
        @State private var way = 0
        @State private var detailed = false

        var body: some View {
            VStack {
                VStack {
                    // INSIDE these braces, because that is where `cards` and
                    // `way` are read: Add builds this closure, and the notes
                    // left standing keep their views.
                    DebugInfoLabel()

                    ForEach(cards) { number in
                        ZStack {
                            Text("Note \(number)")
                                .font(.size(15))
                                .alignment(vertical: .center)
                        }
                        .style(.card)
                        .padding(horizontal: 12, vertical: 8)
                        .background(Palette.raised)
                        .lineWidth(0)
                        .height(40)
                        // HOW IT COMES AND GOES, as the stack gains and drops
                        // it: from the effect to how it stands, and back to the
                        // effect. A note already standing is not moved by a
                        // transition said again.
                        .transition(.symmetric(Self.effect(way)))
                        // UNDER ITS OWN MOTION, whatever carries the notes
                        // below it to their new places.
                        .motionLaw(.spring(response: .milliseconds(450), damping: 0.7))
                    }
                }
                .spacing(6)

                HStack {
                    Picker(Array(Self.ways.indices), selection: $way) { Self.ways[$0] }
                        .accessibilityIdentifier("transition.way")
                    Spacer()
                }

                HStack {
                    Button("Add", action: add)
                        .accessibilityIdentifier("transition.add")

                    // A NOTE REMOVED is no more the stack's at once - the notes
                    // under it close over its place - and is drawn until it has
                    // gone where its transition says.
                    Button("Remove", action: remove)
                        .accessibilityIdentifier("transition.remove")
                }
                .spacing(8)

                HStack {
                    // THE SAME NOTE PUT BACK while it is still leaving goes on
                    // from where it is drawn. A list's item is known by its id
                    // - its number here - as a named view is by its name.
                    Button("Put back", action: putBack)
                        .accessibilityIdentifier("transition.putBack")

                    Button("Clear", action: clear)
                        .accessibilityIdentifier("transition.clear")
                }
                .spacing(8)

                SwitchRow("Details", $detailed)
                    .accessibilityIdentifier("transition.details")

                if detailed {
                    // A VIEW WITH A NAME that comes back while it is still
                    // leaving goes on from where it is drawn: off and on again,
                    // the line neither stands twice nor jumps. It is another
                    // view all the same - its state starts anew.
                    Text("A named line, here while the switch is on.")
                        .font(.size(13))
                        .id("details")
                        .transition(Transition(
                            enter: .opacity.combined(with: .translation(y: -12)),
                            exit: .opacity.combined(with: .translation(y: 12))))
                        .motionLaw(.eased(.milliseconds(900), curve: .sineInOut))
                }
            }
            .spacing(12)
        }

        private func add() {
            cards.insert(next, at: 0)
            next += 1
        }

        private func remove() {
            if !cards.isEmpty { removed.append(cards.removeFirst()) }
        }

        private func putBack() {
            if let number = removed.popLast() { cards.insert(number, at: 0) }
        }

        private func clear() {
            cards.removeAll()
            removed.removeAll()
        }
        """#,
        "TwoFingersSample": #"""
        // Sources/Samples/CustomLayout/TwoFingersSample.swift
        import StateUIFoundation

        /// THE PARAMETERS: how far the ring is turned, a card a unit, and how large it
        /// stands.
        struct Ring: LayoutParameters {
            var turn = 0.0
            var size = 1.0

            static var axes: [WritableKeyPath<Ring, Double>] { [\.turn, \.size] }
        }

        /// The cards: the gallery's groups' pictures.
        static let cards: [ImageSource] = [
            "cat_fundamentals.png", "cat_driven.png", "cat_state.png", "cat_animation.png",
            "cat_basicinput.png", "cat_text.png", "cat_layout.png", "cat_styles.png",
        ]

        /// Where the ring stands on both axes - handed on with `$`, never read in
        /// the body.
        @State private var ring = Ring()

        var body: some View {
            let count = Double(Self.cards.count)

            return Grid {
                Layout(Self.cards, parameters: $ring) { art in
                    ZStack { Image(art).contentMode(.fill) }
                        .shape(.roundedRectangle(14))
                        .clipsContent(true)
                } placements: { context, ring in
                    Self.cards.indices.map { place($0, ring, context.bounds) }
                }
                // TWO FINGERS TURNING turn the ring a card every eighth of a
                // turn, round and round; SPREADING, they grow it from small to
                // large, resting at either or at its own size - both at once.
                .interaction(.simultaneous([
                    .value($ring.turn, gesture: .rotation(degreesPerUnit: 360 / count))
                        .range(0...count).periodic(true).snaps(.every(1)),
                    .value($ring.size, gesture: .magnification)
                        .range(0.6...1.5).snaps([1]),
                ])
                .release(.projected(.eased(.milliseconds(400)))))
            }
            .clipsContent(true)
            // THE LAW `ring` TRAVELS UNDER, wherever it is shown.
            .motionLaw(.spring(response: .milliseconds(420), damping: 0.8), for: $ring)
        }

        /// Where the card at `index` stands: round the middle of the room, turned
        /// to face out, the ring and its cards as large as its size.
        private func place(_ index: Int, _ ring: Ring, _ room: Rect) -> Placement {
            let count = Double(Self.cards.count)
            let angle = (Double(index) + ring.turn) / count * 2 * .pi - .pi / 2
            let radius = min(room.width, room.height) * 0.3 * ring.size
            let width = min(room.width, room.height) * 0.16 * ring.size
            let height = width * 1.4
            let x = room.width / 2 + cos(angle) * radius
            let y = room.height / 2 + sin(angle) * radius

            return Placement(
                Rect(x: x - width / 2, y: y - height / 2, width: width, height: height),
                transform: .rotate(angle * 180 / .pi + 90),
                zIndex: Int(y))
        }
        """#,
        "Uploads": #"""
        // Sources/Samples/State/GateSample.swift
        /// Nothing held back, and busy while any upload runs.
        @State private var uploads = Gate(.runConcurrently)
        @State private var sent: [String] = []

        private let files = ["notes.txt", "photo.png", "song.mp3"]

        var body: some View {
            VStack {
                Text("Send all three, quickly.")
                    .textColor(Palette.subtle)

                ForEach(files) { file in
                    Button("Send \(file)", policy: .through(uploads)) {
                        try await Task.sleep(for: .milliseconds(1500))
                        sent.append(file)
                    }
                }

                Text(uploads.isBusy ? "Uploading…" : "Sent: \(sent.isEmpty ? "nothing" : sent.joined(separator: ", "))")
                    .textColor(Palette.accent)
            }
            .spacing(12)
        }
        """#,
        "UserLocaleSample": #"""
        // Sources/Samples/Environment/UserLocaleSample.swift
        /// The locale, as the host reports it.
        @Environment(\.locale) var locale

        var body: some View {
            VStack {
                // The locale is read here, so a change to it builds this
                // closure.
                DebugInfoLabel()

                Text(locale.language?.identifier ?? "the host has not said")
                    .font(.size(28).weight(.bold))
                    .textAlignment(horizontal: .center)

                Text("language · \(locale.language?.language ?? "not said")")
                    .font(.size(15))
                Text("region · \(locale.language?.region ?? "none")")
                    .font(.size(15))
                // The user's languages, most wanted first - what a
                // localization following the system chooses from.
                Text("languages · \(locale.languages.map(\.identifier).joined(separator: ", "))")
                    .font(.size(15))
                Text("zone · \(locale.timeZone?.identifier ?? "not said")")
                    .font(.size(15))
                Text("clock · \(locale.uses24HourClock ? "24-hour" : "12-hour")")
                    .font(.size(15))
                Text("week starts · \(locale.firstDayOfWeek)")
                    .font(.size(15))
                Text(locale.isMetric ? "metric" : "not metric")
                    .font(.size(15))
            }
            .spacing(10)
        }
        """#,
        "WebBrowserPart": #"""
        // Sources/Samples/Media/WebViewSample.swift
        @State private var hasBack = false
        @State private var hasForward = false
        @State private var status = "nothing has loaded yet"
        @State private var answer = ""

        @State private var browser = Control<WebView>()

        var body: some View {
            Grid {
                VStack {
                    // The grid around this reads the status every page that
                    // loads writes, so this closure is built with it.
                    DebugInfoLabel()

                    HStack {
                        Button("Back", policy: .ignoreWhileRunning) { try await browser.goBack() }
                            .isEnabled(hasBack)

                        Button("Forward", policy: .ignoreWhileRunning) { try await browser.goForward() }
                            .isEnabled(hasForward)

                        Button("Reload", policy: .ignoreWhileRunning) { try await browser.reload() }
                    }
                    .spacing(8)
                    .wraps(true)
                    .alignment(horizontal: .center)
                }
                .spacing(4)
                .gridRow(0)

                // The browser takes the `.fill` row - as tall as the window leaves -
                // and everything around it keeps its own height.
                WebView("https://example.com")
                    .control(browser)
                    // What the view calls itself to the server. Left unwritten it
                    // is the platform's own browser string.
                    .userAgent("StateUI Gallery")
                    .canGoBack(into: $hasBack)
                    .canGoForward(into: $hasForward)
                    .onNavigating { report in
                        status = "fetching \(report.address)"
                    }
                    .onNavigated { report in
                        status = "\(report.result): \(report.address)"
                    }
                    // The platform killed the web content process and left the
                    // view blank. Nothing else reports it.
                    .onProcessTerminated {
                        status = "the web process died - press Reload"
                    }
                    .gridRow(1)

                Text(status)
                    .font(.monospaced.size(12))
                    .textColor(Palette.accent)
                    .gridRow(2)

                Button("Title?", policy: .ignoreWhileRunning) { answer = try await browser.evaluateJavaScript("document.title") }
                    .alignment(horizontal: .center)
                    .gridRow(3)

                Text(answer)
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .gridRow(4)
            }
            .rows(.automatic, .fill, .automatic(count: 3))
            .rowSpacing(12)
        }
        """#,
        "WindowBarSample": #"""
        // Sources/Samples/Windows/WindowBarSample.swift
        /// What the gallery's window says on its bar, written by the sample and declared by the window.
        @MainActor
        final class WindowBarState {
            /// Whether the window's bar carries "Surprise me" on every page.
            @State var showsSurprise = false
        }

        /// The values shared with the gallery window the sample is in.
        let bar: WindowBarState

        var body: some View {
            Toggle("Surprise me on every page", isOn: bar.$showsSurprise).kind(.switch)
                .accessibilityIdentifier("windowBar.surprise")
        }
        """#,
        "WindowClosingSample": #"""
        // Sources/Samples/Windows/WindowClosingSample.swift
        /// Where the gallery is: whether its window asks before it closes is its state.
        let nav: Navigation

        /// The window this page stands in, closed from here.
        @Environment(\.window) private var window

        /// What the last close from here came to.
        @State private var said = ""

        var body: some View {
            VStack {
                Toggle("Ask before closing", isOn: nav.$asksBeforeClosing).kind(.switch)
                    .accessibilityIdentifier("window.closing.asks")

                Button("Close this window", policy: .ignoreWhileRunning) { await close() }
                    .accessibilityIdentifier("window.closing.close")

                Text(said)
                    .font(.size(13))
                    .textColor(Palette.accent)
                    .accessibilityIdentifier("window.closing.said")
            }
            .spacing(10)
        }

        /// Closes the window as a program does: its page is asked as it is for the close button, and a refusal is
        /// thrown here.
        private func close() async {
            do {
                try await window.close()
            } catch WindowError.closeRefused {
                said = "WindowError.closeRefused - the window stays."
            } catch {
                said = "\(error)"
            }
        }
        """#,
        "WindowEditors": #"""
        // Sources/Samples/Windows/WindowEditors.swift
        /// What the galleries' scene keeps for its windows' editors: the handle of each window's field, by its window.
        @MainActor
        final class WindowEditors {
            enum Failure: Error { case noEditor }

            private var fields: [ObjectIdentifier: Control<TextField>] = [:]

            /// A window's field arrived: its handle answers for that window from now on.
            func attach(_ field: Control<TextField>, to window: WindowSession) {
                fields[ObjectIdentifier(window)] = field
            }

            /// A window's field left. Only the handle that left goes with it: a cleanup that comes late takes nothing of
            /// the field standing there since.
            func detach(_ field: Control<TextField>, from window: WindowSession) {
                let key = ObjectIdentifier(window)
                if fields[key] === field { fields.removeValue(forKey: key) }
            }

            /// Focuses the field of `window`, and answers whether it took the focus.
            func focusEditor(in window: WindowSession) async throws -> Bool {
                guard let field = fields[ObjectIdentifier(window)] else { throw Failure.noEditor }
                return try await field.focus()
            }
        }
        """#,
        "WindowEditorsSample": #"""
        // Sources/Samples/Windows/WindowEditorsSample.swift
        /// The scene's: every gallery window is handed the same one.
        let editors: WindowEditors

        @Environment(\.scene) private var scene
        @Environment(\.window) private var window
        @Environment(\.application) private var application

        @State private var draft = ""

        /// This window's handle of its field: a window's state is its view's.
        @State private var editor = Control<TextField>()
        @State private var said = "Open another gallery window, show this page in it, and ask from here."

        var body: some View {
            VStack {
                // The field tells the scene's model as it arrives and as it leaves.
                TextField($draft)
                    .accessibilityIdentifier("windows.editor")
                    .placeholder("This window's editor")
                    .control(editor)
                    .onCreated { [editors, editor, window] in editors.attach(editor, to: window) }
                    .onDestroying { [editors, editor, window] in editors.detach(editor, from: window) }

                ForEach(Array(scene.windows.enumerated()), id: \.offset) { entry in
                    Button(entry.element === window ? "Edit in this window" : "Edit in window \(entry.offset + 1)", policy: .ignoreWhileRunning) { await edit(in: entry.element, entry.offset + 1) }
                        .alignment(horizontal: .center)
                        .accessibilityIdentifier("windows.edit.\(entry.offset + 1)")
                }

                Button("New gallery window", policy: .ignoreWhileRunning) { try await application.openWindow() }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("windows.open")

                Text(said)
                    .accessibilityIdentifier("windows.said")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(12)
        }

        /// Asks the scene's model to edit in `window`, and says what it answered.
        private func edit(in window: WindowSession, _ number: Int) async {
            do {
                said = try await editors.focusEditor(in: window)
                    ? "Window \(number): its editor took the focus."
                    : "Window \(number): its editor declined it."
            } catch WindowEditors.Failure.noEditor {
                said = "Window \(number) shows no editor."
            } catch {
                said = "Window \(number): \(error)"
            }
        }
        """#,
        "WindowLog": #"""
        // Sources/Gallery/WindowLog.swift
        /// What a gallery window has said about its life, numbered, newest last -
        /// kept by the window (`GalleryWindow`), written by `MainPage` as the window
        /// is made and by `WindowPhaseLog` as its phase moves, and read by the
        /// Lifecycle sample.
        @MainActor
        final class WindowLog {
            /// The last six moments, each numbered.
            @State var events: [String] = []

            /// How many moments have come since the window opened - the number in
            /// front of each row, so a repeat plainly reads as a new one.
            @State private(set) var count = 0

            /// Writes one moment in, numbered, keeping the last six - enough to tell
            /// the story without the page growing for ever.
            func note(_ name: String) {
                count += 1
                events = Array((events + ["\(count) · \(name)"]).suffix(6))
            }
        }

        /// The window's phase, one line of the log per moment - a view of its own that
        /// draws nothing, so a phase change builds this rather than the menu holding
        /// it.
        ///
        /// The log's first line is `created`, which `MainPage` writes as the window
        /// is made: `.onChanged` hears a CHANGE. The phase moves from there - active
        /// and inactive as the host activates the window and puts it behind another,
        /// background as it is minimized or goes away - and where the application
        /// stands is `application.phase`, which the Phases sample shows.
        struct WindowPhaseLog: View {
            /// Where the moments are written.
            let log: WindowLog

            /// The window this view stands in, whose phase it follows.
            @Environment(\.window) private var window

            var body: some View {
                Rectangle()
                    .fill(Color(hex: 0x000000, opacity: 0))
                    .width(0)
                    .height(0)
                    .ignoresInput(true)
                    .onChanged(window.phase) { log.note("\(window.phase)") }
            }
        }
        """#,
        "WindowOverlaySample": #"""
        // Sources/Samples/Windows/WindowOverlaySample.swift
        /// Where the gallery is: the window's notice is its state.
        let nav: Navigation

        /// Whether this page's own notice stands over the window.
        @State private var onThisPage = false

        /// Whether the sheet laying a notice of its own shows.
        @State private var sheetShown = false

        var body: some View {
            VStack {
                switchRow(nav.$windowNotice, "Over every page", id: "window.overlay")
                switchRow($onThisPage, "Over this page", id: "window.overlay.page")
                Button("Open a sheet") { sheetShown = true }
                    .accessibilityIdentifier("window.overlay.sheet")
            }
            .spacing(10)
            .overlays {
                if onThisPage {
                    WindowNotice(words: "Over this page", shown: $onThisPage)
                        .alignment(vertical: .bottom)
                }
            }
            .sheet(isPresented: $sheetShown) {
                NoticedSheet(shown: $sheetShown)
            }
        }

        /// A switch and what it says, told apart for scripts by `id`.
        private func switchRow(_ value: Binding<Bool>, _ words: String, id: String) -> some View {
            Toggle(words, isOn: value).kind(.switch)
                .accessibilityIdentifier(id)
        }

        /// A sheet laying a notice of its own over itself, over the window's notices.
        struct NoticedSheet: View {
            /// Whether the sheet shows: its Close button closes it, on a touch screen with no key to.
            @Binding var shown: Bool

            @State private var noticed = true

            var body: some View {
                VStack {
                    Toggle("Over this sheet", isOn: $noticed).kind(.switch)
                        .accessibilityIdentifier("window.overlay.sheet.notice")
                    Button("Close") { shown = false }
                        .accessibilityIdentifier("window.overlay.sheet.close")
                }
                .spacing(16)
                .alignment(horizontal: .center, vertical: .center)
                .overlays {
                    if noticed {
                        WindowNotice(words: "Over this sheet", shown: $noticed)
                    }
                }
            }
        }

        /// A notice laid over the window or a sheet: a line with its own way out, at the top unless it says otherwise.
        struct WindowNotice: View {
            let words: String

            /// Whether it stands; its button takes it away.
            @Binding var shown: Bool

            var body: some View {
                HStack {
                    Text(words)
                        .textColor(.white)
                        .alignment(vertical: .center)
                    Button("Dismiss") { shown = false }
                        .accessibilityIdentifier("window.overlay.dismiss")
                }
                .spacing(12)
                .padding(horizontal: 16, vertical: 8)
                .background(Palette.accent)
                .shape(.roundedRectangle(10))
                .margin(12)
                .alignment(horizontal: .center, vertical: .top)
            }
        }
        """#,
        "WindowPhaseSample": #"""
        // Sources/Samples/Windows/WindowPhaseSample.swift
        /// The application as it runs.
        @Environment(\.application) var application

        /// The galleries - the scene the page is in.
        @Environment(\.scene) var scene

        /// The window this page is in.
        @Environment(\.window) var window

        var body: some View {
            VStack {
                DebugInfoLabel()

                PhaseRow(name: "application", value: "\(application.phase)")   // active, inactive or background
                PhaseRow(name: "the galleries", value: "\(scene.phase)")   // active, inactive or background
                PhaseRow(name: "this window", value: "\(window.phase)")   // active, inactive or background

                Text(verdict)
                    .font(.size(14))
                    .textColor(Palette.accent)
                    .textAlignment(horizontal: .center)
            }
            .spacing(10)
        }

        /// What the three say together.
        private var verdict: String {
            if application.phase == .background {
                return "The application is out of sight."
            }

            if application.phase != .active {
                return "Another application is in front."
            }

            if scene.phase != .active {
                return "Another scene is in front of the galleries."
            }

            return "A gallery window is the one in front."
        }

        /// One phase: whose it is, and where it stands.
        private struct PhaseRow: View {
            let name: String
            let value: String

            var body: some View {
                HStack {
                    Text(name)
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .width(110)
                        .alignment(vertical: .center)

                    Text(value)
                        .font(.size(24).weight(.bold))
                        .alignment(vertical: .center)
                }
                .spacing(12)
                .alignment(horizontal: .center)
            }
        }
        """#,
        "WindowSample": #"""
        // Sources/Samples/Windows/WindowSample.swift
        @Environment(\.device) private var device
        @Environment(\.window) private var window

        @State private var renames = 0
        @State private var maximizable = true
        @State private var minimizable = true
        @State private var bounded = false
        @State private var width = 0.0
        @State private var height = 0.0

        var body: some View {
            VStack {
                DebugInfoLabel()

                Text(window.title ?? "Platform title")
                    .font(.size(15).weight(.bold))

                HStack {
                    action("Rename") {
                        renames += 1
                        window.title = "Gallery \(renames)"
                    }
                    .accessibilityIdentifier("window.rename")

                    if device.honors(WindowContract.x), device.honors(WindowContract.y) {
                        action("Move to 80, 80") {
                            window.x = 80
                            window.y = 80
                        }
                        .accessibilityIdentifier("window.move")
                    }
                }
                .spacing(10)

                HStack {
                    action("900 × 650") {
                        window.width = 900
                        window.height = 650
                    }
                    .accessibilityIdentifier("window.compact")

                    action("1100 × 800") {
                        window.width = 1100
                        window.height = 800
                    }
                    .accessibilityIdentifier("window.regular")
                }
                .spacing(10)

                if device.honors(WindowContract.isMaximizable) {
                    option("Can maximize", id: "window.maximize", value: $maximizable)
                        .onChanged(maximizable) {
                            window.isMaximizable = maximizable
                        }
                }

                if device.honors(WindowContract.isMinimizable) {
                    option("Can minimize", id: "window.minimize", value: $minimizable)
                        .onChanged(minimizable) {
                            window.isMinimizable = minimizable
                        }
                }

                if device.honors(WindowContract.maximumWidth), device.honors(WindowContract.maximumHeight) {
                    // A maximum bounds maximizing too: maximized, the window grows to
                    // it at most, and on a Mac it takes no full screen.
                    option("At most 1200 × 900", id: "window.bounded", value: $bounded)
                        .onChanged(bounded) {
                            window.maximumWidth = bounded ? 1200 : nil
                            window.maximumHeight = bounded ? 900 : nil
                        }
                }

                Text("Sample frame: \(Int(width)) × \(Int(height))")
                    .font(.size(13))
                    .textColor(Palette.accent)
            }
            .spacing(12)
            .samples(\.layoutFrame[in: .global]) { frame in
                width = frame.width
                height = frame.height
            }
        }

        /// An action that writes the surrounding window session.
        private func action(_ title: String, _ write: @escaping () -> Void) -> some View {
            Button(title) { write() }
        }

        /// A native boolean window capability.
        private func option(_ title: String, id: String, value: Binding<Bool>) -> some View {
            Toggle(title, isOn: value).kind(.switch)
                .accessibilityIdentifier(id)
        }
        """#,
        "WorkFromCode": #"""
        // Sources/Samples/State/GateSample.swift
        /// A draft that saves through its own gate, whoever asks.
        @MainActor
        final class Draft {
            let saving = Gate(.ignoreWhileRunning)
            @State var saves = 0

            /// Saves, unless a save is under way: the gate lets this one go.
            func save() {
                Task(gate: saving) {
                    try await Task.sleep(for: .milliseconds(1500))
                    self.saves += 1
                }
            }
        }

        @State private var draft = Draft()
        @State private var autosave = Ticker(every: .seconds(3))

        var body: some View {
            VStack {
                Text("Start the autosave, and watch Save dim while it saves.")
                    .textColor(Palette.subtle)

                HStack {
                    // No await: the press asks the draft, whose own gate decides.
                    Button("Save") { draft.save() }
                        .isEnabled(!draft.saving.isBusy)
                        .accessibilityIdentifier("gate.draft.save")

                    Button(autosave.isRunning ? "Stop autosave" : "Start autosave") { autosave.isRunning ? autosave.stop() : autosave.start() }
                        .accessibilityIdentifier("gate.draft.autosave")
                }
                .spacing(10)

                Text(draft.saving.isBusy ? "Saving…" : "Saves: \(draft.saves)")
                    .textColor(Palette.accent)
            }
            .spacing(12)
            .onCreated { autosave.onTick = { draft.save() } }
            .onDestroying { autosave.stop() }
        }
        """#,
        "WrittenInPlacePart": #"""
        // Sources/Samples/Media/WebViewSample.swift
        var body: some View {
            WebView(html: "<meta name='viewport' content='width=device-width'><h2>Written in place</h2><p>No network involved.</p>")
        }
        """#,
        "extending.md.properties": #"""
        // Sources/Samples/Interop/RatingBar.swift
        /// The RatingBar's own properties. The control wears them and so does its
        /// style, so each setter is written once.
        public protocol RatingBarProperties: PropertyContainer {}

        extension RatingBarProperties {
            /// How many stars are filled, 0 through the bar's stars.
            public func rating(_ value: Double) -> Modified {
                setValue(RatingBarContract.rating, value)
            }

            /// How many stars the bar has - five unless said.
            public func maximum(_ value: Double) -> Modified {
                setValue(RatingBarContract.maximum, value)
            }
        }

        /// A style can target the bar: a style target names the node type a style
        /// resolves by - the bar's contract's.
        extension RatingBar: StyleTarget {
            public static var nodeType: NodeType { RatingBarContract.nodeType }
        }

        /// A style of the bar offers the bar's own setters.
        extension Styling: RatingBarProperties where Target == RatingBar {}
        """#,
        "extending.md.state": #"""
        // Sources/Samples/Interop/RatingBar.swift
        /// How many stars are filled, animated by the host from a state.
        ///
        ///     try await $stars.motionChannel?.move(to: 5, .eased(.milliseconds(1200))).result()
        ///
        /// `.animated`: the host animates it on the state's channel, and a tap the
        /// native bar reports lands on the state before `.onRatingChanged(_:)`
        /// hears it.
        ///
        /// On the control and not on `RatingBarProperties`: a style wears that
        /// protocol, and a style has no state to follow.
        public func rating(_ state: Binding<Double>) -> Modified {
            setValue(RatingBarContract.rating, on: state, as: .animated)
        }
        """#,
    ]
}

#if APPKIT || UIKIT || ANDROID || WINUI || GTK || WEB
extension Listings {
    /// The hosts' own code, which only a host's build shows.
    fileprivate static let ofHosts: [String: String] = [
        "Cube3DSample.Android.glsl": #"""
        // Platforms/Android/Swift/Host/GLESCube3DView.swift
        // The vertex shader, compiled for OpenGL ES 3.0: a corner carries its face's brightness in w, and the
        // color is the frame's.
        layout(location = 0) in vec4 corner;
        uniform mat4 transform;
        uniform vec4 color;
        out vec4 painted;
        void main() {
            gl_Position = transform * vec4(corner.xyz, 1.0);
            painted = vec4(color.rgb * corner.w, color.a);
        }

        // The fragment shader: every point of a face takes the color its corners were painted.
        precision mediump float;
        in vec4 painted;
        out vec4 fragment;
        void main() { fragment = painted; }
        """#,
        "Cube3DSample.Android.java": #"""
        // Platforms/Android/Java/dev/stateui/gallery/Cube3DView.java
        /**
         * The surface a cube is drawn into by the Swift half, with OpenGL ES: a TextureView, drawn as a view is, so the
         * opacity, transform and clip StateUI puts on every view hold for it. It hands its surface over as it comes and goes,
         * and asks for the display's frames while it spins and stands in a window.
         */
        final class Cube3DView extends TextureView implements TextureView.SurfaceTextureListener, Choreographer.FrameCallback {
            private static final float SIDE = 240;

            private final long control;
            private final float density;
            private Surface surface;
            private boolean spinning = true;
            private boolean following;

            Cube3DView(Context context, long control) {
                super(context);
                this.control = control;
                density = context.getResources().getDisplayMetrics().density;
                setSurfaceTextureListener(this);
            }

            /** Whether the cube turns: frames come only while it does. */
            void setSpinning(boolean value) {
                spinning = value;
                follow();
            }

            @Override
            protected void onMeasure(int width, int height) {
                int side = Math.round(SIDE * density);
                setMeasuredDimension(resolveSize(side, width), resolveSize(side, height));
            }

            @Override
            protected void onAttachedToWindow() {
                super.onAttachedToWindow();
                follow();
            }

            @Override
            protected void onDetachedFromWindow() {
                super.onDetachedFromWindow();
                follow();
            }

            @Override
            public void onSurfaceTextureAvailable(SurfaceTexture texture, int width, int height) {
                surface = new Surface(texture);
                GalleryNatives.surfaceReady(control, surface, width, height);
                follow();
            }

            @Override
            public void onSurfaceTextureSizeChanged(SurfaceTexture texture, int width, int height) {
                if (surface != null) GalleryNatives.surfaceReady(control, surface, width, height);
            }

            @Override
            public boolean onSurfaceTextureDestroyed(SurfaceTexture texture) {
                GalleryNatives.surfaceGone(control);
                surface.release();
                surface = null;
                follow();
                return true;
            }

            @Override
            public void onSurfaceTextureUpdated(SurfaceTexture texture) {}

            @Override
            public void doFrame(long nanoseconds) {
                if (!following) return;
                GalleryNatives.cubeFrame(control, nanoseconds);
                Choreographer.getInstance().postFrameCallback(this);
            }

            /** Asks for frames while the cube spins on a surface in a window, and for none otherwise. */
            private void follow() {
                boolean wanted = spinning && surface != null && isAttachedToWindow();
                if (wanted == following) return;
                following = wanted;
                if (wanted) {
                    Choreographer.getInstance().postFrameCallback(this);
                } else {
                    Choreographer.getInstance().removeFrameCallback(this);
                }
            }
        }

        // Platforms/Android/Java/dev/stateui/gallery/GalleryNatives.java
        /**
         * What the gallery's own Android views tell its Swift half, each by the number
         * its control was made with. The Swift half answers each, in Host/GalleryNatives.swift.
         */
        final class GalleryNatives {
            private GalleryNatives() {}

            /** A traffic light's lamp was tapped, counted from the top. */
            static native void lampTapped(long control, int lamp);

            /** A rating bar's user chose a rating. */
            static native void rated(long control, double rating);

            /** A cube's surface came, or changed its size in pixels. */
            static native void surfaceReady(long control, Surface surface, int width, int height);

            /** A cube's surface is going: nothing draws into it once this returns. */
            static native void surfaceGone(long control);

            /** A display frame for a cube, while it asks for them. */
            static native void cubeFrame(long control, long nanoseconds);

            /** A map's user tapped it, where the place under the finger is. */
            static native void locationClicked(long control, double latitude, double longitude);

            /** A map's user selected the marker of {@code number}. */
            static native void markerSelected(long control, long number);

            /** A map's user asked for the details of the marker of {@code number}. */
            static native void markerDetails(long control, long number);

            /** The battery said its level, 0 to 1, and whether it charges. */
            static native void batteryChanged(double level, boolean charging);
        }
        """#,
        "Cube3DSample.Android.swift": #"""
        // Platforms/Android/Swift/Host/GLESCube3DView.swift
        /// A cube drawn with OpenGL ES 3.0 into the surface of the gallery's own Java view, dev.stateui.gallery.Cube3DView -
        /// a TextureView that asks for the display's frames while the cube spins and stands in a window. The Swift half is
        /// Sources/Samples/Interop/Cube3D.swift.
        @MainActor
        final class GLESCube3DView: AndroidControl {
            let view: JavaObject

            /// How long the cube's edge is, as a share of the view.
            var cubeSize = 0.6 {
                didSet { if cubeSize != oldValue { draw() } }
            }

            /// Which color it is painted.
            var color = CubeColor.teal {
                didSet { if color != oldValue { draw() } }
            }

            /// Whether it turns. Stopped, it holds the angle it had, and turns on from there once it spins again: its
            /// first frame then counts no time.
            var isSpinning = true {
                didSet {
                    guard isSpinning != oldValue else { return }
                    lastFrame = 0
                    Java.call(view.reference, Self.setSpinning, .bool(isSpinning))
                }
            }

            private let number: Int64

            /// The surface drawn into, while the view has one: its window, the EGL objects over it, its size in pixels.
            private var drawing: Drawing?

            /// The angle turned, and the display's time of the frame it last turned on - 0 for none yet.
            private var angle = 0.0
            private var lastFrame: Int64 = 0

            private static let viewClass = Java.findClass("dev/stateui/gallery/Cube3DView")
            private static let make = Java.method(viewClass, "<init>", "(Landroid/content/Context;J)V")
            private static let setSpinning = Java.method(viewClass, "setSpinning", "(Z)V")

            init() {
                number = GalleryControls.reserve()
                view = Java.new(Self.viewClass, Self.make, .object(AndroidHost.context), .long(number))
                GalleryControls.hold(self, as: number)
            }

            isolated deinit {
                drawing?.close()
                GalleryControls.forget(number)
            }

            /// The view's surface came, or changed size: the EGL context and the cube's program are made the first time.
            func surfaceReady(_ surface: jobject?, environment: UnsafeMutablePointer<JNIEnv?>?, width: Int32, height: Int32) {
                if drawing == nil, let surface, let window = ANativeWindow_fromSurface(environment, surface) {
                    drawing = Drawing(window: window)
                }
                drawing?.size = (width, height)
                lastFrame = 0
                draw()
            }

            /// The view's surface is going: nothing is drawn into it again.
            func surfaceGone() {
                drawing?.close()
                drawing = nil
            }

            /// One display frame while spinning: the angle moves by the time since the last, in seconds.
            func frame(at time: Int64) {
                if lastFrame != 0 { angle += Double(time - lastFrame) / 1_000_000_000 }
                lastFrame = time
                draw()
            }

        }

        extension GLESCube3DView {
            /// Adds the cube for `Cube3DContract`. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIControls.add(Cube3DContract.self, create: { _ in GLESCube3DView() }) { cube in
                    cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
                    cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
                    cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
                }
            }
        }
        """#,
        "Cube3DSample.AppKit.metal": #"""
        // Platforms/AppKit/Host/MetalCube3DView.swift
        // Compiled as MetalCube3DView is made. A vertex is one float4 - the
        // corner in xyz, the face's brightness in w - so there is no struct
        // whose padding Swift and Metal could measure differently.
        #include <metal_stdlib>
        using namespace metal;

        struct Uniforms {
            float4x4 transform;
            float4 color;
        };

        struct Painted {
            float4 position [[position]];
            float4 color;
        };

        vertex Painted cube_vertex(const device float4 *corners [[buffer(0)]],
                                   constant Uniforms &uniforms [[buffer(1)]],
                                   uint id [[vertex_id]]) {
            float4 corner = corners[id];

            Painted out;
            out.position = uniforms.transform * float4(corner.xyz, 1.0);
            out.color = float4(uniforms.color.rgb * corner.w, 1.0);
            return out;
        }

        fragment float4 cube_fragment(Painted in [[stage_in]]) {
            return in.color;
        }
        """#,
        "Cube3DSample.AppKit.swift": #"""
        // Platforms/AppKit/Host/MetalCube3DView.swift
        /// A cube turning on the GPU - an ordinary `MTKView` that knows nothing of
        /// StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `Cube3DContract`, and
        /// that registration is the whole bridge. The Swift half is
        /// Sources/Samples/Interop/Cube3D.swift.
        ///
        /// Its shaders are compiled FROM SOURCE as the view is made, so the
        /// application ships no `.metal` file and its build needs nothing added to it.
        ///
        /// It renders in `draw(_:)` rather than through an `MTKViewDelegate`: a view
        /// that draws itself needs no second object, and this way the drawing runs
        /// where every other `NSView` draws.
        final class MetalCube3DView: MTKView {
            /// How long the cube's edge is, as a share of the room it is given: 1
            /// turns corner to corner inside the view.
            var cubeSize: Double = 0.6 {
                didSet { if cubeSize != oldValue { drawIfStill() } }
            }

            /// Which color the cube is painted, as the member number the Swift side
            /// sends: teal 0, amber 1, violet 2. Anything else is teal.
            var color: Int32 = 0 {
                didSet { if color != oldValue { drawIfStill() } }
            }

            /// Whether the cube turns. Stopped, it holds the angle it had.
            var isSpinning: Bool = true {
                didSet {
                    guard isSpinning != oldValue else { return }

                    // The clock restarts with the motion, or the time spent stopped
                    // would arrive as one jump.
                    lastTime = CACurrentMediaTime()
                    resumeOrStop()
                }
            }

            private static let colors: [SIMD3<Float>] = [
                SIMD3(0.161, 0.722, 0.678),
                SIMD3(0.961, 0.710, 0.275),
                SIMD3(0.580, 0.443, 0.929),
            ]

            /// The eight corners as six faces, each face two triangles. `xyz` is the
            /// corner and `w` is how brightly that face takes the color - which is
            /// what makes a solid read as a solid.
            private static let corners: [SIMD4<Float>] = {
                let faces: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, Float)] = [
                    (SIMD3(1, -1, -1), SIMD3(1, 1, -1), SIMD3(1, 1, 1), SIMD3(1, -1, 1), 1.00),
                    (SIMD3(-1, -1, -1), SIMD3(-1, 1, -1), SIMD3(-1, 1, 1), SIMD3(-1, -1, 1), 0.55),
                    (SIMD3(-1, 1, -1), SIMD3(1, 1, -1), SIMD3(1, 1, 1), SIMD3(-1, 1, 1), 0.88),
                    (SIMD3(-1, -1, -1), SIMD3(1, -1, -1), SIMD3(1, -1, 1), SIMD3(-1, -1, 1), 0.42),
                    (SIMD3(-1, -1, 1), SIMD3(1, -1, 1), SIMD3(1, 1, 1), SIMD3(-1, 1, 1), 0.97),
                    (SIMD3(-1, -1, -1), SIMD3(1, -1, -1), SIMD3(1, 1, -1), SIMD3(-1, 1, -1), 0.50),
                ]

                return faces.flatMap { a, b, c, d, shade in
                    [a, b, c, a, c, d].map { SIMD4($0.x, $0.y, $0.z, shade) }
                }
            }()

            /// What the vertex function is handed for the whole frame.
            ///
            /// Its layout is the shader's: a 4x4 of floats, then four floats. Both
            /// sides measure 80 bytes, which is what lets it cross as raw bytes.
            private struct Uniforms {
                var transform: simd_float4x4
                var color: SIMD4<Float>
            }

            private let queue: MTLCommandQueue?
            private var pipeline: MTLRenderPipelineState?
            private var depth: MTLDepthStencilState?
            private var mesh: MTLBuffer?

            private var angle: Double = 0
            private var lastTime: CFTimeInterval = CACurrentMediaTime()

            /// The view, its pipeline and its mesh, built once.
            ///
            /// A machine with no Metal device leaves the pipeline empty and the view
            /// draws its background alone - a gallery is worth more than a crash.
            init() {
                let device = MTLCreateSystemDefaultDevice()
                queue = device?.makeCommandQueue()

                super.init(frame: .zero, device: device)

                colorPixelFormat = .bgra8Unorm
                depthStencilPixelFormat = .depth32Float
                clearColor = MTLClearColor(red: 0.102, green: 0.090, blue: 0.145, alpha: 1)
                preferredFramesPerSecond = 60

                wantsLayer = true
                layer?.cornerRadius = 18
                layer?.masksToBounds = true

                guard let device else { return }

                mesh = device.makeBuffer(
                    bytes: Self.corners,
                    length: MemoryLayout<SIMD4<Float>>.stride * Self.corners.count)

                let describedDepth = MTLDepthStencilDescriptor()
                describedDepth.depthCompareFunction = .less
                describedDepth.isDepthWriteEnabled = true
                depth = device.makeDepthStencilState(descriptor: describedDepth)

                pipeline = Self.pipeline(on: device, colorFormat: colorPixelFormat)
            }

            @available(*, unavailable)
            required init(coder: NSCoder) {
                fatalError("MetalCube3DView is created in code")
            }

            /// Square, and big enough to see a solid turn in.
            override var intrinsicContentSize: NSSize {
                NSSize(width: 240, height: 240)
            }

            /// Nothing turns while the view is off screen, and nothing is left turning
            /// behind it: the loop stops with the window it was shown in.
            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()

                lastTime = CACurrentMediaTime()
                resumeOrStop()
            }

            /// One frame: the angle the clock has reached, the cube at the size and
            /// color it was given.
            override func draw(_ dirtyRect: NSRect) {
                let now = CACurrentMediaTime()
                let elapsed = now - lastTime
                lastTime = now

                // Only a turning cube moves with the clock. Stopped, the frame drawn
                // for a changed size or color finds the angle where it was left.
                if isSpinning {
                    angle += elapsed
                }

                guard let pipeline, let mesh, let queue,
                      let pass = currentRenderPassDescriptor,
                      let drawable = currentDrawable,
                      let buffer = queue.makeCommandBuffer(),
                      let encoder = buffer.makeRenderCommandEncoder(descriptor: pass),
                      drawableSize.height > 0
                else { return }

                var uniforms = Uniforms(
                    transform: transform(aspect: Float(drawableSize.width / drawableSize.height)),
                    color: Self.paint(color))

                encoder.setRenderPipelineState(pipeline)
                encoder.setDepthStencilState(depth)
                encoder.setVertexBuffer(mesh, offset: 0, index: 0)
                encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: Self.corners.count)
                encoder.endEncoding()

                buffer.present(drawable)
                buffer.commit()
            }

            /// Where the cube stands, how big it is, and how it is turned - one matrix
            /// the vertex function multiplies each corner by.
            private func transform(aspect: Float) -> simd_float4x4 {
                let scale = Float(max(0, min(1, cubeSize)))
                let turn = Float(angle)

                return Self.perspective(fieldOfView: 50 * .pi / 180, aspect: aspect)
                    * Self.translation(z: -4)
                    * Self.rotation(aroundX: turn * 0.35)
                    * Self.rotation(aroundY: turn * 0.60)
                    * Self.scaling(scale)
            }

            /// The color a member number names, opaque - teal for a number naming
            /// none, so a value from outside the vocabulary paints rather than
            /// vanishes.
            private static func paint(_ color: Int32) -> SIMD4<Float> {
                let index = Int(color)
                let rgb = colors.indices.contains(index) ? colors[index] : colors[0]

                return SIMD4(rgb, 1)
            }

            /// Turning, or stopped where it stands - and never running for a view no
            /// window shows.
            private func resumeOrStop() {
                isPaused = window == nil || !isSpinning
            }

            /// Draws the one frame a stopped cube needs to show a changed size or
            /// color. A turning one is already drawing.
            private func drawIfStill() {
                guard isPaused, window != nil else { return }

                draw()
            }

        }

        // MARK: - Registration

        extension MetalCube3DView {
            /// Adds the cube for `Cube3DContract`. Said once, before the application
            /// runs.
            ///
            /// A view that draws on the GPU registers exactly like one that draws with a
            /// layer: an `MTKView` is an `NSView`. It reports nothing, so `create` only
            /// makes it - every member here goes one way, from the description to the
            /// frames. Every host draws the cube in its own way; a build for no host -
            /// the gallery's own tests - has nothing to draw it with, so it declares no
            /// cube. This file names it with no condition around it because nothing but
            /// an AppKit build compiles this folder.
            @MainActor
            static func register() {
                StateUIControls.add(Cube3DContract.self, create: { _ -> MetalCube3DView in
                    MetalCube3DView()
                }) { cube in
                    cube.property(Cube3DContract.size) { view, size in
                        view.cubeSize = size ?? 0.6
                    }
                    cube.property(Cube3DContract.color) { view, color in
                        view.color = (color ?? .teal).rawValue
                    }
                    cube.property(Cube3DContract.isSpinning) { view, spinning in
                        view.isSpinning = spinning ?? true
                    }
                }
            }
        }
        """#,
        "Cube3DSample.GTK.glsl": #"""
        // Platforms/GTK/Host/OpenGLCube3DWidget.swift
        // GLSL 3.30 core, compiled from source as the area is realized. A corner carries the brightness of its face
        // in w; the color comes with each frame.
        layout(location = 0) in vec4 corner;
        uniform mat4 transform;
        uniform vec4 color;
        out vec4 painted;
        void main() {
            gl_Position = transform * vec4(corner.xyz, 1.0);
            painted = vec4(color.rgb * corner.w, color.a);
        }

        in vec4 painted;
        out vec4 fragment;
        void main() { fragment = painted; }
        """#,
        "Cube3DSample.GTK.swift": #"""
        // Platforms/GTK/Host/OpenGLCube3DWidget.swift
        /// A cube drawn by OpenGL 3.3 core in a `GtkGLArea`, turning on the widget's frame clock - a widget that knows
        /// nothing of StateUI. The Swift half is Sources/Samples/Interop/Cube3D.swift.
        ///
        /// Its GL calls go through libepoxy, the loader GTK itself draws with. A `GTKControl` is an object holding the widget
        /// it shows.
        @MainActor
        final class OpenGLCube3DWidget: GTKControl {
            let widget: UnsafeMutablePointer<GtkWidget>

            /// How long the cube's edge is, as a share of the area.
            var cubeSize = 0.6 {
                didSet { if cubeSize != oldValue { gtk_gl_area_queue_render(area) } }
            }

            /// Which color it is painted.
            var color = CubeColor.teal {
                didSet { if color != oldValue { gtk_gl_area_queue_render(area) } }
            }

            /// Whether it turns. Stopped, it holds the angle it had.
            var isSpinning = true {
                didSet { if isSpinning != oldValue { followClock() } }
            }

            /// An area asking GTK for OpenGL 3.3 core with a depth buffer, its GL made where the widget is realized.
            init() {
                widget = gtk_gl_area_new()
                g_object_ref_sink(widget)
                gtk_widget_set_size_request(widget, 240, 240)
                gtk_gl_area_set_required_version(area, 3, 3)
                gtk_gl_area_set_allowed_apis(area, GDK_GL_API_GL)
                gtk_gl_area_set_has_depth_buffer(area, 1)

                // "realize" compiles the shaders and loads the corners, "render" draws a frame, "unrealize" lets them go,
                // and "map" forgets the last frame, so the cube does not leap by the time it spent off screen.
                // Each a C callback, handed the control as its data: it lives as long as its widget.
                let me = Unmanaged.passUnretained(self).toOpaque()
                let realized: @convention(c) (OpaquePointer?, gpointer?) -> Void = { _, data in
                    MainActor.assumeIsolated { OpenGLCube3DWidget.from(data).realize() }
                }
                let unrealized: @convention(c) (OpaquePointer?, gpointer?) -> Void = { _, data in
                    MainActor.assumeIsolated { OpenGLCube3DWidget.from(data).unrealize() }
                }
                let render: @convention(c) (OpaquePointer?, OpaquePointer?, gpointer?) -> gboolean = { _, _, data in
                    MainActor.assumeIsolated { OpenGLCube3DWidget.from(data).render() }
                }
                let mapped: @convention(c) (OpaquePointer?, gpointer?) -> Void = { _, data in
                    MainActor.assumeIsolated { OpenGLCube3DWidget.from(data).lastFrame = 0 }
                }
                for (signal, handler) in [
                    ("realize", unsafeBitCast(realized, to: GCallback.self)),
                    ("unrealize", unsafeBitCast(unrealized, to: GCallback.self)),
                    ("render", unsafeBitCast(render, to: GCallback.self)),
                    ("map", unsafeBitCast(mapped, to: GCallback.self)),
                ] {
                    g_signal_connect_data(UnsafeMutableRawPointer(widget), signal, handler, me, nil, GConnectFlags(rawValue: 0))
                }
                followClock()
            }

            /// Turns on the widget's frames while spinning: GTK ticks only a mapped widget, so the cube stops behind a page
            /// the user has left. A stopped cube still owes one frame to a value that changed.
            private func followClock() {
                if isSpinning, tick == 0 {
                    lastFrame = 0
                    let turn: @convention(c) (UnsafeMutablePointer<GtkWidget>?, OpaquePointer?, gpointer?) -> gboolean = {
                        _, clock, data in
                        nonisolated(unsafe) let clock = clock
                        return MainActor.assumeIsolated { OpenGLCube3DWidget.from(data).turn(at: gdk_frame_clock_get_frame_time(clock)) }
                    }
                    tick = gtk_widget_add_tick_callback(widget, turn, Unmanaged.passUnretained(self).toOpaque(), nil)
                } else if !isSpinning, tick != 0 {
                    gtk_widget_remove_tick_callback(widget, tick)
                    tick = 0
                }
            }

            /// Clears to the housing's color and draws the cube: turned, scaled and seen in perspective.
            private func render() -> gboolean {
                epoxy_glClearColor(0.102, 0.090, 0.145, 1)
                epoxy_glClear(GLbitfield(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT))
                guard program != 0 else { return 1 }

                epoxy_glEnable(GLenum(GL_DEPTH_TEST))
                epoxy_glUseProgram(program)
                let width = Double(max(gtk_widget_get_width(widget), 1))
                let height = Double(max(gtk_widget_get_height(widget), 1))
                var transform = Self.transform(aspect: width / height, turn: angle, scale: min(max(cubeSize, 0), 1))
                epoxy_glUniformMatrix4fv(transformAt, 1, GLboolean(GL_FALSE), &transform)
                let (red, green, blue) = Self.colors[Int(color.rawValue)]
                epoxy_glUniform4f(colorAt, red, green, blue, 1)
                epoxy_glBindVertexArray(vertexArray)
                epoxy_glDrawArrays(GLenum(GL_TRIANGLES), 0, GLsizei(Self.corners.count / 4))
                return 1
            }

            extension OpenGLCube3DWidget {
                /// Adds the cube for `Cube3DContract`. Said once, before the application runs.
                @MainActor
                static func register() {
                    StateUIControls.add(Cube3DContract.self, create: { _ in OpenGLCube3DWidget() }) { cube in
                        cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
                        cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
                        cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
                    }
                }
            }
        """#,
        "Cube3DSample.UIKit.metal": #"""
        // Platforms/UIKit/Host/MetalCube3DView.swift
        // The cube's shaders, compiled from this source as the view is made. A
        // corner is one float4: its position in xyz, its face's brightness in w.
        #include <metal_stdlib>
        using namespace metal;

        struct Uniforms {
            float4x4 transform;
            float4 color;
        };

        struct Painted {
            float4 position [[position]];
            float4 color;
        };

        vertex Painted cube_vertex(const device float4 *corners [[buffer(0)]],
                                   constant Uniforms &uniforms [[buffer(1)]],
                                   uint id [[vertex_id]]) {
            float4 corner = corners[id];

            Painted out;
            out.position = uniforms.transform * float4(corner.xyz, 1.0);
            out.color = float4(uniforms.color.rgb * corner.w, 1.0);
            return out;
        }

        fragment float4 cube_fragment(Painted in [[stage_in]]) {
            return in.color;
        }
        """#,
        "Cube3DSample.UIKit.swift": #"""
        // Platforms/UIKit/Host/MetalCube3DView.swift
        /// A cube turning on the GPU - an ordinary `MTKView` that knows nothing of
        /// StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `Cube3DContract`, and
        /// that registration is the whole bridge. The Swift half is
        /// Sources/Samples/Interop/Cube3D.swift.
        ///
        /// Its shaders are compiled FROM SOURCE as the view is made, so the
        /// application ships no `.metal` file and its build needs nothing added to it.
        ///
        /// It renders in `draw(_:)` rather than through an `MTKViewDelegate`: a view
        /// that draws itself needs no second object, and this way the drawing runs
        /// where every other `UIView` draws.
        final class MetalCube3DView: MTKView {

            /// How long the cube's edge is, as a share of the room it is given: 1
            /// turns corner to corner inside the view.
            var cubeSize: Double = 0.6 {
                didSet { if cubeSize != oldValue { drawIfStill() } }
            }

            /// Which color the cube is painted, as the member number the Swift side
            /// sends: teal 0, amber 1, violet 2. Anything else is teal.
            var color: Int32 = 0 {
                didSet { if color != oldValue { drawIfStill() } }
            }

            /// Whether the cube turns. Stopped, it holds the angle it had.
            var isSpinning: Bool = true {
                didSet {
                    guard isSpinning != oldValue else { return }

                    // The clock restarts with the motion, or the time spent stopped
                    // would arrive as one jump.
                    lastTime = CACurrentMediaTime()
                    resumeOrStop()
                }
            }

            /// The view, its pipeline and its mesh, built once.
            ///
            /// A machine with no Metal device leaves the pipeline empty and the view
            /// draws its background alone - a gallery is worth more than a crash.
            init() {
                let device = MTLCreateSystemDefaultDevice()
                queue = device?.makeCommandQueue()

                super.init(frame: .zero, device: device)

                colorPixelFormat = .bgra8Unorm
                depthStencilPixelFormat = .depth32Float
                clearColor = MTLClearColor(red: 0.102, green: 0.090, blue: 0.145, alpha: 1)
                preferredFramesPerSecond = 60

                layer.cornerRadius = 18
                layer.masksToBounds = true

                guard let device else { return }

                mesh = device.makeBuffer(
                    bytes: Self.corners,
                    length: MemoryLayout<SIMD4<Float>>.stride * Self.corners.count)

                let describedDepth = MTLDepthStencilDescriptor()
                describedDepth.depthCompareFunction = .less
                describedDepth.isDepthWriteEnabled = true
                depth = device.makeDepthStencilState(descriptor: describedDepth)

                pipeline = Self.pipeline(on: device, colorFormat: colorPixelFormat)
            }

            /// Nothing turns while the view is off screen, and nothing is left turning
            /// behind it: the loop stops with the window it was shown in.
            override func didMoveToWindow() {
                super.didMoveToWindow()

                lastTime = CACurrentMediaTime()
                resumeOrStop()
            }

            /// One frame: the angle the clock has reached, the cube at the size and
            /// color it was given.
            override func draw(_ rect: CGRect) {
                let now = CACurrentMediaTime()
                let elapsed = now - lastTime
                lastTime = now

                // Only a turning cube moves with the clock. Stopped, the frame drawn
                // for a changed size or color finds the angle where it was left.
                if isSpinning {
                    angle += elapsed
                }

                guard let pipeline, let mesh, let queue,
                      let pass = currentRenderPassDescriptor,
                      let drawable = currentDrawable,
                      let buffer = queue.makeCommandBuffer(),
                      let encoder = buffer.makeRenderCommandEncoder(descriptor: pass),
                      drawableSize.height > 0
                else { return }

                var uniforms = Uniforms(
                    transform: transform(aspect: Float(drawableSize.width / drawableSize.height)),
                    color: Self.paint(color))

                encoder.setRenderPipelineState(pipeline)
                encoder.setDepthStencilState(depth)
                encoder.setVertexBuffer(mesh, offset: 0, index: 0)
                encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: Self.corners.count)
                encoder.endEncoding()

                buffer.present(drawable)
                buffer.commit()
            }

            /// Turning, or stopped where it stands - and never running for a view no
            /// window shows.
            private func resumeOrStop() {
                isPaused = window == nil || !isSpinning
            }

        }

        extension MetalCube3DView {
            /// Adds the cube for `Cube3DContract`. Said once, before the application
            /// runs.
            ///
            /// A view that draws on the GPU registers exactly like one that draws with a
            /// layer: an `MTKView` is a `UIView`. It reports nothing, so `create` only
            /// makes it - every member here goes one way, from the description to the
            /// frames. This file names the cube with no condition around it because
            /// nothing but a UIKit build compiles this folder.
            @MainActor
            static func register() {
                StateUIControls.add(Cube3DContract.self, create: { _ -> MetalCube3DView in
                    MetalCube3DView()
                }) { cube in
                    cube.property(Cube3DContract.size) { view, size in
                        view.cubeSize = size ?? 0.6
                    }
                    cube.property(Cube3DContract.color) { view, color in
                        view.color = (color ?? .teal).rawValue
                    }
                    cube.property(Cube3DContract.isSpinning) { view, spinning in
                        view.isSpinning = spinning ?? true
                    }
                }
            }
        }
        """#,
        "Cube3DSample.Web.javascript": #"""
        // Platforms/Web/Page/cube3d.js
        // <gallery-cube3d>: a cube drawn by WebGL 2 on a canvas of its own, turning on the browser's display frames while
        // it is in view - an element that knows nothing of StateUI. Its attributes say what it is: `size`, the edge as a
        // share of its room from 0 to 1; `color`, 0 teal, 1 amber, 2 violet; `spinning`, present while it turns. The Swift
        // half is Platforms/Web/Host/WebGLCube3DView.swift.

        const colors = [[0.161, 0.722, 0.678], [0.961, 0.710, 0.275], [0.580, 0.443, 0.929]];

        // Six faces of two triangles each, every corner its position and its face's brightness in w.
        const corners = new Float32Array([
          [[[1, -1, -1], [1, 1, -1], [1, 1, 1], [1, -1, 1]], 1.00],
          [[[-1, -1, -1], [-1, 1, -1], [-1, 1, 1], [-1, -1, 1]], 0.55],
          [[[-1, 1, -1], [1, 1, -1], [1, 1, 1], [-1, 1, 1]], 0.88],
          [[[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1]], 0.42],
          [[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], 0.97],
          [[[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1]], 0.50],
        ].flatMap(([face, shade]) => [0, 1, 2, 0, 2, 3].flatMap((at) => [...face[at], shade])));

        const vertexShader = `#version 300 es
        layout(location = 0) in vec4 corner;
        uniform mat4 transform;
        uniform vec4 color;
        out vec4 painted;
        void main() {
          gl_Position = transform * vec4(corner.xyz, 1.0);
          painted = vec4(color.rgb * corner.w, color.a);
        }`;

        const fragmentShader = `#version 300 es
        precision mediump float;
        in vec4 painted;
        out vec4 fragment;
        void main() { fragment = painted; }`;

        class Cube3D extends HTMLElement {
          static observedAttributes = ["size", "color", "spinning"];

          constructor() {
            super();
            const shadow = this.attachShadow({ mode: "open" });
            shadow.innerHTML = `<style>
              :host { display: block; position: relative; min-width: 240px; min-height: 240px; }
              canvas { position: absolute; inset: 0; width: 100%; height: 100%; display: block; border-radius: inherit; }
              p { position: absolute; inset: 0; margin: auto; height: fit-content; text-align: center; color: #bbb; font: 14px system-ui; }
            </style><canvas></canvas>`;
            this.canvas = shadow.querySelector("canvas");
            this.angle = 0;
            this.lastFrame = 0;
            this.inView = false;
            this.canvas.addEventListener("webglcontextlost", (lost) => { lost.preventDefault(); this.gl = null; });
            this.canvas.addEventListener("webglcontextrestored", () => this.makeContext());
          }

          connectedCallback() {
            if (!this.gl) this.makeContext();
            this.resized = new ResizeObserver(() => this.draw());
            this.resized.observe(this);
            // The cube turns only where the user can see it: behind a page left, it holds its angle.
            this.seen = new IntersectionObserver(([entry]) => {
              this.inView = entry.isIntersecting;
              this.follow();
            });
            this.seen.observe(this);
          }

          disconnectedCallback() {
            this.resized?.disconnect();
            this.seen?.disconnect();
            this.inView = false;
            this.follow();
          }

          attributeChangedCallback() {
            this.follow();
            this.draw();
          }

          get size() { return Math.min(Math.max(Number(this.getAttribute("size") ?? 0.6), 0), 1); }
          get color() { return colors[Number(this.getAttribute("color") ?? 0)] ?? colors[0]; }
          get spinning() { return this.hasAttribute("spinning"); }

          // The shaders, the corners and where the uniforms stand, made in the canvas's own context.
          makeContext() {
            const gl = this.canvas.getContext("webgl2", { antialias: true });
            if (!gl) {
              this.shadowRoot.append(Object.assign(document.createElement("p"), { textContent: "This browser draws no WebGL 2." }));
              return;
            }
            const program = gl.createProgram();
            for (const [kind, source] of [[gl.VERTEX_SHADER, vertexShader], [gl.FRAGMENT_SHADER, fragmentShader]]) {
              const shader = gl.createShader(kind);
              gl.shaderSource(shader, source);
              gl.compileShader(shader);
              gl.attachShader(program, shader);
              gl.deleteShader(shader);
            }
            gl.linkProgram(program);
            const vertexArray = gl.createVertexArray();
            gl.bindVertexArray(vertexArray);
            gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
            gl.bufferData(gl.ARRAY_BUFFER, corners, gl.STATIC_DRAW);
            gl.enableVertexAttribArray(0);
            gl.vertexAttribPointer(0, 4, gl.FLOAT, false, 16, 0);
            this.gl = gl;
            this.program = program;
            this.vertexArray = vertexArray;
            this.transformAt = gl.getUniformLocation(program, "transform");
            this.colorAt = gl.getUniformLocation(program, "color");
            this.draw();
          }

          // Turns on the display's frames while spinning in view; a stopped cube still owes one frame to a value changed.
          follow() {
            const turns = this.spinning && this.inView;
            if (turns && !this.frame) {
              this.lastFrame = 0;
              const turn = (time) => {
                if (this.lastFrame) this.angle += (time - this.lastFrame) / 1000;
                this.lastFrame = time;
                this.draw();
                this.frame = requestAnimationFrame(turn);
              };
              this.frame = requestAnimationFrame(turn);
            } else if (!turns && this.frame) {
              cancelAnimationFrame(this.frame);
              this.frame = 0;
            }
          }

          // Clears to the housing's color and draws the cube: turned, scaled and seen in perspective.
          draw() {
            const gl = this.gl;
            if (!gl) return;
            const ratio = devicePixelRatio || 1;
            const width = Math.max(1, Math.round(this.clientWidth * ratio)), height = Math.max(1, Math.round(this.clientHeight * ratio));
            if (this.canvas.width !== width) this.canvas.width = width;
            if (this.canvas.height !== height) this.canvas.height = height;
            gl.viewport(0, 0, width, height);
            gl.clearColor(0.102, 0.090, 0.145, 1);
            gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
            gl.enable(gl.DEPTH_TEST);
            gl.useProgram(this.program);
            gl.uniformMatrix4fv(this.transformAt, false, transform(width / height, this.angle, this.size));
            gl.uniform4f(this.colorAt, ...this.color, 1);
            gl.bindVertexArray(this.vertexArray);
            gl.drawArrays(gl.TRIANGLES, 0, corners.length / 4);
          }
        }

        customElements.define("gallery-cube3d", Cube3D);
        """#,
        "Cube3DSample.Web.swift": #"""
        // Platforms/Web/Host/WebGLCube3DView.swift
        /// A cube drawn by WebGL 2 in the page: the gallery's own element, `<gallery-cube3d>` of Page/cube3d.js, which knows
        /// nothing of StateUI - told what it is through its attributes. The Swift half is Sources/Samples/Interop/Cube3D.swift.
        @MainActor
        final class WebGLCube3DView: WebControl {
            let element = WebDOMElement(tag: "gallery-cube3d")

            /// How long the cube's edge is, as a share of the element.
            var cubeSize = 0.6 {
                didSet { if cubeSize != oldValue { element.setAttribute("size", String(cubeSize)) } }
            }

            /// Which color it is painted, as the element reads it: the vocabulary's member number.
            var color = CubeColor.teal {
                didSet { if color != oldValue { element.setAttribute("color", String(color.rawValue)) } }
            }

            /// Whether it turns. Stopped, it holds the angle it had.
            var isSpinning = true {
                didSet { if isSpinning != oldValue { element.setAttribute("spinning", isSpinning ? "" : nil) } }
            }

            init() {
                element.setAttribute("size", String(cubeSize))
                element.setAttribute("color", String(color.rawValue))
                element.setAttribute("spinning", "")
            }
        }

        extension WebGLCube3DView {
            /// Adds the cube for `Cube3DContract`. Said once, before the application runs.
            static func register() {
                StateUIControls.add(Cube3DContract.self, create: { _ in WebGLCube3DView() }) { cube in
                    cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
                    cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
                    cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
                }
            }
        }
        """#,
        "Cube3DSample.WinUI.cpp": #"""
        // Platforms/WinUI/Relay/Cube3D.cpp
        // A cube drawn by Direct3D 11.1 into WinUI's SwapChainPanel - an element that knows nothing of StateUI. Its device
        // asks for feature level 11_1 alone; its swap chain is the panel's, sized in pixels for the panel's scale; it turns
        // on WinUI's frames only while it spins and stands on screen, so nothing turns behind a page the user has left, and
        // a value changed while it stands still draws the one frame it needs.

        namespace {
            // First what a cube draws with: its paints, its shaders, and its device, corners and swap chain - made once, and
            // sized again with the panel by standChain. Then the drawing itself, and the frames it follows.

                /// Clears to the housing's color and draws the cube: turned, scaled and seen in perspective.
                void draw(Cube &cube) {
                    auto panel = cube.panel.get();
                    if (!panel || panel.ActualWidth() < 1 || panel.ActualHeight() < 1) return;
                    standChain(cube, panel);

                    float const housing[4] = {0.102f, 0.090f, 0.145f, 1};
                    auto target = cube.target.get();
                    cube.context->OMSetRenderTargets(1, &target, cube.depth.get());
                    cube.context->ClearRenderTargetView(target, housing);
                    cube.context->ClearDepthStencilView(cube.depth.get(), D3D11_CLEAR_DEPTH, 1, 0);
                    D3D11_VIEWPORT viewport{0, 0, static_cast<float>(cube.width), static_cast<float>(cube.height), 0, 1};
                    cube.context->RSSetViewports(1, &viewport);

                    Frame frame{};
                    transform(double(cube.width) / cube.height, cube.angle, std::clamp(cube.size, 0.0, 1.0), frame.transform);
                    auto const &paint = paints[std::clamp(cube.color, 0, 2)];
                    std::copy(paint, paint + 3, frame.color);
                    frame.color[3] = 1;
                    cube.context->UpdateSubresource(cube.frame.get(), 0, nullptr, &frame, 0, 0);

                    UINT const stride = 4 * sizeof(float), offset = 0;
                    auto corners = cube.corners.get();
                    auto constants = cube.frame.get();
                    cube.context->IASetInputLayout(cube.layout.get());
                    cube.context->IASetVertexBuffers(0, 1, &corners, &stride, &offset);
                    cube.context->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
                    cube.context->VSSetShader(cube.vertexShader.get(), nullptr, 0);
                    cube.context->VSSetConstantBuffers(0, 1, &constants);
                    cube.context->PSSetShader(cube.pixelShader.get(), nullptr, 0);
                    cube.context->RSSetState(cube.bothSides.get());
                    cube.context->OMSetDepthStencilState(cube.nearest.get(), 0);
                    cube.context->Draw(36, 0);
                    check_hresult(cube.chain->Present(1, 0));
                }

                /// Follows WinUI's frames while the cube spins and stands on screen, and lets go of them otherwise.
                void followFrames(std::shared_ptr<Cube> const &cube) {
                    auto follows = static_cast<bool>(cube->rendering);
                    if (cube->spinning && cube->shown && !follows) {
                        cube->lastFrame = -1;
                        std::weak_ptr<Cube> weak = cube;
                        cube->rendering = xaml::Media::CompositionTarget::Rendering(
                            [weak](auto const &, winrt::Windows::Foundation::IInspectable const &args) {
                                auto cube = weak.lock();
                                if (!cube) return;
                                try {
                                    auto now = std::chrono::duration<double>(
                                        args.as<xaml::Media::RenderingEventArgs>().RenderingTime()).count();
                                    if (cube->lastFrame >= 0) cube->angle += now - cube->lastFrame;
                                    cube->lastFrame = now;
                                    draw(*cube);
                                } catch (...) {
                                    report("drawing the cube");
                                }
                            });
                    } else if (!(cube->spinning && cube->shown) && follows) {
                        xaml::Media::CompositionTarget::Rendering(cube->rendering);
                        cube->rendering = {};
                    }
                }
            }

            extern "C" GalleryObjectRef gallery_cube_make(void) {
                try {
                    controls::SwapChainPanel panel;
                    panel.MinWidth(240);
                    panel.MinHeight(240);
                    auto cube = std::make_shared<Cube>();
                    cube->panel = winrt::make_weak(panel);
                    std::weak_ptr<Cube> weak = cube;
                    panel.Loaded([weak](auto const &, auto const &) {
                        if (auto cube = weak.lock()) {
                            cube->shown = true;
                            followFrames(cube);
                            try { draw(*cube); } catch (...) { report("drawing the cube"); }
                        }
                    });
                    panel.Unloaded([weak](auto const &, auto const &) {
                        if (auto cube = weak.lock()) {
                            cube->shown = false;
                            followFrames(cube);
                        }
                    });
                    auto redraw = [weak](auto const &, auto const &) {
                        if (auto cube = weak.lock()) {
                            try { draw(*cube); } catch (...) { report("drawing the cube"); }
                        }
                    };
                    panel.SizeChanged(redraw);
                    panel.CompositionScaleChanged(redraw);
                    cubes[identity(panel)] = cube;
                    return detach(panel);
                } catch (...) {
                    report("making a cube");
                    return nullptr;
                }
            }

            extern "C" void gallery_cube_set(GalleryObjectRef handle, double size, int32_t color, bool spinning) {
                try {
                    auto found = cube(handle);
                    if (!found) return;
                    found->size = size;
                    found->color = color;
                    found->spinning = spinning;
                    followFrames(found);
                    if (found->shown) draw(*found);
                } catch (...) {
                    report("setting the cube");
                }
            }
        """#,
        "Cube3DSample.WinUI.hlsl": #"""
        // Platforms/WinUI/Relay/Cube3D.cpp
        // Compiled by D3DCompile as the cube's device is made: `vertex` as vs_5_0, `pixel` as ps_5_0. A corner
        // carries its face's brightness in w; the color is the frame's.
        cbuffer Frame : register(b0) { float4x4 transform; float4 color; };
        struct Corner { float4 at : POSITION; };
        struct Painted { float4 position : SV_POSITION; float4 color : COLOR; };
        Painted vertex(Corner corner) {
            Painted painted;
            painted.position = mul(transform, float4(corner.at.xyz, 1));
            painted.color = float4(color.rgb * corner.at.w, color.a);
            return painted;
        }
        float4 pixel(Painted painted) : SV_TARGET { return painted.color; }
        """#,
        "Cube3DSample.WinUI.swift": #"""
        // Platforms/WinUI/Host/Direct3DCube3DControl.swift
        /// A cube drawn by Direct3D 11.1 in a SwapChainPanel the gallery's relay makes - Platforms/WinUI/Relay/Cube3D.cpp,
        /// an element that knows nothing of StateUI. It turns on WinUI's frames only while it spins and stands on screen.
        /// The Swift half is Sources/Samples/Interop/Cube3D.swift.
        @MainActor
        final class Direct3DCube3DControl: WinUIControl {
            // The relay's SwapChainPanel: a WinUIControl is the object holding the element it shows.
            let element: OpaquePointer

            /// How long the cube's edge is, as a share of the panel.
            var cubeSize = 0.6 {
                didSet { if cubeSize != oldValue { tell() } }
            }

            /// Which color it is painted.
            var color = CubeColor.teal {
                didSet { if color != oldValue { tell() } }
            }

            /// Whether it turns. Stopped, it holds the angle it had.
            var isSpinning = true {
                didSet { if isSpinning != oldValue { tell() } }
            }

            init() {
                element = gallery_cube_make()!
            }

            isolated deinit {
                gallery_cube_close(element)
                gallery_winui_release(element)
            }

                private func tell() {
                    gallery_cube_set(element, cubeSize, color.rawValue, isSpinning)
                }
            }

            // MARK: - Registration

            extension Direct3DCube3DControl {
                /// Adds the cube for `Cube3DContract`. Said once, before the application runs.
                @MainActor
                static func register() {
                    StateUIControls.add(Cube3DContract.self, create: { _ in Direct3DCube3DControl() }) { cube in
                        cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
                        cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
                        cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
                    }
                }
            }
        """#,
        "InteropActsSample.Android.java": #"""
        // Platforms/Android/Java/dev/stateui/gallery/GalleryDevice.java
        /** What the gallery's own acts and events ask of the device: its log and its battery. */
        final class GalleryDevice {
            private GalleryDevice() {}

            /** Writes `line` to Android's log, where logcat reads it. */
            static void log(String line) {
                Log.i("Gallery", line);
            }

            /** The battery's level, 0 to 1 - 0 where the device has none - and 1 where it charges, else 0. */
            static double[] battery(Context context) {
                return reading(context.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED)));
            }

            /** Tells each change of the battery - the one standing first - until the receiver is unregistered. */
            static BroadcastReceiver watchBattery(Context context) {
                BroadcastReceiver receiver = new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context context, Intent intent) {
                        double[] battery = reading(intent);
                        GalleryNatives.batteryChanged(battery[0], battery[1] != 0);
                    }
                };
                IntentFilter filter = new IntentFilter(Intent.ACTION_BATTERY_CHANGED);
                if (Build.VERSION.SDK_INT >= 33) {
                    context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED);
                } else {
                    context.registerReceiver(receiver, filter);
                }
                return receiver;
            }

            /** A battery status read as `battery` gives it: the level, 0 to 1, and 1 where it charges, else 0. */
            private static double[] reading(Intent status) {
                if (status == null) return new double[] {0, 0};
                int level = status.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
                int scale = status.getIntExtra(BatteryManager.EXTRA_SCALE, -1);
                int state = status.getIntExtra(BatteryManager.EXTRA_STATUS, -1);
                boolean charging = state == BatteryManager.BATTERY_STATUS_CHARGING || state == BatteryManager.BATTERY_STATUS_FULL;
                return new double[] {level >= 0 && scale > 0 ? (double) level / scale : 0, charging ? 1 : 0};
            }
        }

        // Platforms/Android/Java/dev/stateui/gallery/RatingBarView.java
        /** Fades the bar out and back, as its act asks. */
        void flash() {
            animate().alpha(0.25f).setDuration(120).withEndAction(() -> animate().alpha(1).setDuration(120));
        }
        """#,
        "InteropActsSample.Android.load.swift": #"""
        // Platforms/Android/Swift/GalleryAndroid.swift
        // What Android calls as it loads this library, on the UI thread: the application is named to the host, this head
        // says what it answers for the application - the controls it realizes, the acts it performs, the events it raises,
        // each in Host/ beside this file - and the host registers the native methods its activity calls.
        @_cdecl("JNI_OnLoad")
        public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
            MainActor.assumeIsolated {
                GalleryApp.register()
                GalleryControls.register()
                GalleryActs.register()
                GalleryEventSources.register()
            }
            return AndroidHost.load(machine)
        }
        """#,
        "InteropActsSample.Android.swift": #"""
        // Platforms/Android/Swift/Host/GalleryActs.swift
        /// The acts the gallery performs on this head: its log and its battery, asked of the device through the gallery's
        /// own Java, dev.stateui.gallery.GalleryDevice.
        enum GalleryActs {
            /// Registers each act with the host. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIActs.add(GalleryContract.log) { line in
                    Java.frame { Java.callStatic(Self.device, Self.log, .object(Java.string(line))) }
                }

                StateUIActs.add(GalleryContract.batteryLevel) {
                    // The sticky ACTION_BATTERY_CHANGED, read in GalleryDevice.java.
                    battery()
                }
            }

            /// The battery's level, 0 to 1 - 0 where the device has none - and whether it charges.
            @MainActor
            static func battery() -> (Double, Bool) {
                let reading = Java.frame { () -> [Double] in
                    var values = [0.0, 0.0]
                    guard let array: jobject = Java.callStatic(Self.device, Self.batteryNow, .object(AndroidHost.context))
                    else { return values }
                    values.withUnsafeMutableBufferPointer { Java.jni.GetDoubleArrayRegion(Java.env, array, 0, 2, $0.baseAddress) }
                    return values
                }
                return (reading[0], reading[1] != 0)
            }

            @MainActor private static let device = Java.findClass("dev/stateui/gallery/GalleryDevice")
            @MainActor private static let log = Java.staticMethod(device, "log", "(Ljava/lang/String;)V")
            @MainActor private static let batteryNow = Java.staticMethod(device, "battery", "(Landroid/content/Context;)[D")
        }

        // Platforms/Android/Swift/Host/RatingBarView.swift
        extension RatingBarView {
            /// Adds the bar for `RatingBarContract`, and the act on it. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
                    let bar = RatingBarView()
                    bar.onRatingChanged = { rating in
                        reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
                    }
                    return bar
                }) { bar in
                    // The stars and the rating come together: a rating stands within the stars, whichever of the two changed.
                    bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
                        control.show(
                            rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
                    }
                    bar.declares(RatingBarContract.ratingChanged)
                }

                // An act on a control is its control's: the place its handle sent is turned back into the control
                // this host made, and the performer is handed that control.
                StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
                    // The Java view fades itself, with its own animate().
                    bar.flash()
                }
            }
        }
        """#,
        "InteropActsSample.AppKit.swift": #"""
        // Platforms/AppKit/Host/GalleryActs.swift
        /// The gallery's own acts, as this host answers them.
        ///
        /// `GalleryContract` declares each name with what it takes and answers - see
        /// Sources/Samples/Interop/GalleryContract.swift - and this is the half that
        /// performs them. An act on a control is its view's, registered beside
        /// it: `RatingBarView.register()` performs `flash`. `GalleryContract.nobody` is registered nowhere on purpose: the
        /// "Calling AppKit" sample calls it to show what a missing registration does.
        enum GalleryActs {
            /// Registers every act this host performs. Said once, before the
            /// application runs.
            @MainActor
            static func register() {
                // A performer is handed the arguments its act declares and answers
                // the values it declares.
                StateUIActs.add(GalleryContract.log) { line in
                    Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
                }

                StateUIActs.add(GalleryContract.batteryLevel) {
                    battery()
                }
            }

        }

        // Platforms/AppKit/Host/RatingBarView.swift
        extension RatingBarView {
            /// Adds the bar for `RatingBarContract`, and performs the act on one.
            /// Said once, before the application runs.
            @MainActor
            static func register() {

                        // An act on one bar: the place its handle sent is turned back into the
                        // view this host made, and the performer is handed that view.
                        StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
                            bar.flash()
                        }
                    }
                }

        // Platforms/AppKit/main.swift
        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        """#,
        "InteropActsSample.GTK.swift": #"""
        // Platforms/GTK/Host/GalleryActs.swift
        /// The gallery's own acts, as this host answers them.
        ///
        /// `GalleryContract` declares each name with what it takes and answers - see
        /// Sources/Samples/Interop/GalleryContract.swift - and this is the half that performs them. An act on a control
        /// is its control's, registered beside it: `RatingBarWidget.register()` performs `flash`. `GalleryContract.nobody` is
        /// registered nowhere on purpose: the "Calling GTK" sample calls it to show what a missing registration does.
        enum GalleryActs {
            /// Registers every act this host performs. Said once, before the application runs.
            @MainActor
            static func register() {
                // A performer is handed the arguments its act declares and answers the values it declares.
                // GLib's own log, where journalctl reads it.
                StateUIActs.add(GalleryContract.log) { line in
                    g_log_default_handler("Gallery", STATEUI_LOG_LEVEL_MESSAGE, line, nil)
                }
                // The battery, as UPower tells it on the system bus.
                StateUIActs.add(GalleryContract.batteryLevel) {
                    GalleryPower.battery()
                }
            }

        // Platforms/GTK/Host/RatingBarWidget.swift
        extension RatingBarWidget {
            /// Adds the bar for `RatingBarContract`, and the act on one bar. Said once, before the application runs.
            @MainActor
            static func register() {

                        // An act on one bar: the place its handle sent is turned back into the control this host made.
                        // The performer is handed that control, and flash() dims it and brings it back with libadwaita's animation.
                        StateUIActs.add(RatingBarContract.flash, on: RatingBarWidget.self) { bar in
                            bar.flash()
                        }
                    }
                }

        // Platforms/GTK/main.swift
        // Name the gallery to the host, then say what this host answers for it before it runs: the controls it realizes,
        // the acts it performs, and the pushes it reports - each in Host/ beside this file.
        GalleryApp.register()
        // Each control's own register(), at the end of its file: its widget, and any act on it.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        """#,
        "InteropActsSample.UIKit.swift": #"""
        // Platforms/UIKit/Host/GalleryActs.swift
        /// The gallery's own acts, as this host answers them.
        ///
        /// `GalleryContract` declares each name with what it takes and answers - see
        /// Sources/Samples/Interop/GalleryContract.swift - and this is the half that
        /// performs them. An act on a control is its view's, registered beside
        /// it: `RatingBarView.register()` performs `flash`. `GalleryContract.nobody` is registered nowhere on purpose: the
        /// "Calling UIKit" sample calls it to show what a missing registration does.
        enum GalleryActs {
            /// Registers every act this host performs. Said once, before the
            /// application runs.
            @MainActor
            static func register() {
                StateUIActs.add(GalleryContract.log) { line in
                    Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
                }

                StateUIActs.add(GalleryContract.batteryLevel) {
                    battery()
                }
            }

        }

        // Platforms/UIKit/Host/RatingBarView.swift
        extension RatingBarView {
            /// Adds the bar for `RatingBarContract`, and performs the act on one.
            /// Said once, before the application runs.
            @MainActor
            static func register() {

                        // An act on one bar: the place its handle sent is turned back into the
                        // view this host made, and the performer is handed that view.
                        StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
                            bar.flash()
                        }
                    }
                }

        // Platforms/UIKit/main.swift
        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()

        UIKitHost.run()
        """#,
        "InteropActsSample.Web.javascript": #"""
        // Platforms/Web/Page/gallery-acts.js
        // The gallery's own acts as the page's scripts answer them, and what they tell: the browser's console and its
        // battery, wherever the browser offers it. The Swift half is Platforms/Web/Host/GalleryActs.swift and
        // GalleryEventSources.swift.
        // The page loads this script before the application starts.

        // A line for the log: the browser's console, where its developer tools read it.
        StateUI.acts.log = (line) => {
          console.log(line);
          return "";
        };

        // The battery as two words, its level from 0 to 1 and whether it charges; a browser that says nothing of it - a
        // desktop's mains, Safari, Firefox - answers 0.
        const battery = navigator.getBattery?.().catch(() => null) ?? Promise.resolve(null);
        const said = (power) => (power ? `${power.level} ${power.charging}` : "0 false");

        StateUI.acts.batteryLevel = async () => said(await battery);
        """#,
        "InteropActsSample.Web.swift": #"""
        // Platforms/Web/Host/GalleryActs.swift
        /// The gallery's own acts, as this host answers them: through the page's own scripts, Page/gallery-acts.js, which
        /// reach the browser's console and battery.
        ///
        /// `GalleryContract` declares each name with what it takes and answers - see
        /// Sources/Samples/Interop/GalleryContract.swift - and this is the half that performs them. An act on a control
        /// is its control's, registered beside it: `RatingBarElement.register()` performs `flash`. `GalleryContract.nobody` is
        /// registered nowhere on purpose: the "Calling Web" sample calls it to show what a missing registration does.
        enum GalleryActs {
            /// Registers every act this host performs. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIActs.add(GalleryContract.log) { line in
                    _ = try await StateUIScripts.call("log", line)
                }
                StateUIActs.add(GalleryContract.batteryLevel) {
                    battery(try await StateUIScripts.call("batteryLevel"))
                }
            }

            /// The battery as the page's scripts say it - its level from 0 to 1 and whether it charges, two words - 0 where
            /// they say nothing of it.
            static func battery(_ words: String) -> (Double, Bool) {
                let said = words.split(separator: " ")
                return (said.first.flatMap { Double($0) } ?? 0, said.count > 1 && said[1] == "true")
            }
        }

        // Platforms/Web/Host/RatingBarElement.swift
        /// Dims the bar and brings it back: the element's own animation of its opacity.
        func flash() {
            element.call("flash")
        }

        // An act on one bar: the place its handle sent is turned back into the control this host made.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarElement.self) { bar in
            bar.flash()
        }
        """#,
        "InteropActsSample.WinUI.cpp": #"""
        // Platforms/WinUI/Relay/System.cpp
        // The battery as Windows knows it: the power status every desktop reads, and the notices Windows sends as the
        // battery's charge or the power source changes.

        // The reading GalleryPower.battery() in the Swift half calls: for the battery act, and after each notice.
        extern "C" void gallery_battery(double *level, bool *charging) {
            try {
                *level = 0;
                *charging = false;
                SYSTEM_POWER_STATUS status{};
                // No system battery, or a charge Windows does not know: nothing to say.
                if (!GetSystemPowerStatus(&status) || (status.BatteryFlag & 128) || status.BatteryLifePercent > 100) return;
                *level = status.BatteryLifePercent / 100.0;
                *charging = status.ACLineStatus == 1;
            } catch (...) {
                report("reading the battery");
            }
        }
        """#,
        "InteropActsSample.WinUI.flash.cpp": #"""
        // Platforms/WinUI/Relay/Controls.cpp
        // The act on the bar: a Storyboard fading WinUI's RatingControl down and back, twice.
        extern "C" void gallery_rating_bar_flash(GalleryObjectRef bar) {
            try {
                auto rating = as<controls::RatingControl>(bar);
                animation::DoubleAnimation fade;
                fade.From(1.0);
                fade.To(0.25);
                fade.Duration(xaml::DurationHelper::FromTimeSpan(std::chrono::milliseconds(120)));
                fade.AutoReverse(true);
                fade.RepeatBehavior(animation::RepeatBehaviorHelper::FromCount(2));
                // Stopped, the opacity is the host's again.
                fade.FillBehavior(animation::FillBehavior::Stop);
                animation::Storyboard::SetTarget(fade, rating);
                animation::Storyboard::SetTargetProperty(fade, L"Opacity");
                animation::Storyboard flash;
                flash.Children().Append(fade);
                flash.Begin();
            } catch (...) {
                report("flashing a rating bar");
            }
        }
        """#,
        "InteropActsSample.WinUI.swift": #"""
        // Platforms/WinUI/Host/GalleryActs.swift
        /// The gallery's own acts, as this host answers them.
        ///
        /// `GalleryContract` declares each name with what it takes and answers - see
        /// Sources/Samples/Interop/GalleryContract.swift - and this is the half that performs them. An act on a control
        /// is its control's, registered beside it: `RatingBarControl.register()` performs `flash`. `GalleryContract.nobody` is
        /// registered nowhere on purpose: the "Calling WinUI" sample calls it to show what a missing registration does.
        enum GalleryActs {
            /// Registers every act this host performs. Said once, before the application runs.
            @MainActor
            static func register() {
                // The log needs no relay: Swift calls Win32 itself - OutputDebugStringW, which a debugger reads.
                StateUIActs.add(GalleryContract.log) { line in
                    line.withCString(encodedAs: UTF16.self) { OutputDebugStringW($0) }
                }
                // The power status, GetSystemPowerStatus, read by the gallery's relay.
                StateUIActs.add(GalleryContract.batteryLevel) {
                    GalleryPower.battery()
                }
            }
        }

        // Platforms/WinUI/Host/RatingBarControl.swift
        extension RatingBarControl {
            /// Adds the bar for `RatingBarContract`, and performs the `flash` act on it. Said once, before the application runs.
            @MainActor
            static func register() {

                        // An act on one bar: the place its handle sent is turned back into the control this host made.
                        StateUIActs.add(RatingBarContract.flash, on: RatingBarControl.self) { bar in
                            // A Storyboard in the relay fades the bar's opacity down and back, twice.
                            bar.flash()
                        }
                    }
                }

        // Platforms/WinUI/main.swift
        // Before WinUIHost.run(): every control - RatingBarControl.register() among them - and every act.
        GalleryControls.register()
        GalleryActs.register()
        """#,
        "InteropControlSample.Android.controls.swift": #"""
        // Platforms/Android/Swift/Host/GalleryControls.swift
        /// Registers every control this host realizes. Said once, as the library loads.
        @MainActor
        static func register() {
            TrafficLightView.register()
            RatingBarView.register()
            GLESCube3DView.register()
            GoogleMapView.register()
        }
        """#,
        "InteropControlSample.Android.java": #"""
        // Platforms/Android/Java/dev/stateui/gallery/TrafficLightView.java
        /** Three lamps in a dark housing, one lit; a tap on a lamp is told, and lights nothing by itself. */
        final class TrafficLightView extends View {
            private static final int[] LAMPS = {0xFFE5484D, 0xFFF5B546, 0xFF46B45F};
            private static final float LAMP = 44, SPACING = 10, PADDING = 12;

            private final long control;
            private final float density;
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final RectF housing = new RectF();
            private int signal = -1;

            TrafficLightView(Context context, long control) {
                super(context);
                this.control = control;
                density = context.getResources().getDisplayMetrics().density;
                setClickable(true);
            }

            /** Which lamp is lit, from the top; none for any other number. */
            void setSignal(int lamp) {
                if (lamp == signal) return;
                signal = lamp;
                invalidate();
            }

            /** How big it is, which the host asks by measuring it as Android measures any view. */
            @Override
            protected void onMeasure(int width, int height) {
                setMeasuredDimension(
                        resolveSize(Math.round((PADDING * 2 + LAMP) * density), width),
                        resolveSize(Math.round((PADDING * 2 + LAMP * 3 + SPACING * 2) * density), height));
            }

            @Override
            protected void onDraw(Canvas canvas) {
                housing.set(0, 0, getWidth(), getHeight());
                paint.setColor(0xFF1A1725);
                canvas.drawRoundRect(housing, 18 * density, 18 * density, paint);
                for (int lamp = 0; lamp < 3; lamp++) {
                    paint.setColor(lamp == signal ? LAMPS[lamp] : (LAMPS[lamp] & 0x00FFFFFF) | 0x2E000000);
                    canvas.drawCircle(getWidth() / 2f, center(lamp), LAMP / 2 * density, paint);
                }
            }

            /** Tells a tapped lamp to the Swift half by the number it made this view with; whoever owns the state decides. */
            @Override
            public boolean onTouchEvent(MotionEvent event) {
                if (event.getActionMasked() == MotionEvent.ACTION_UP) {
                    for (int lamp = 0; lamp < 3; lamp++) {
                        if (Math.abs(event.getY() - center(lamp)) <= LAMP / 2 * density) {
                            GalleryNatives.lampTapped(control, lamp);
                            break;
                        }
                    }
                }
                return true;
            }

            private float center(int lamp) {
                return (PADDING + LAMP / 2 + lamp * (LAMP + SPACING)) * density;
            }
        }
        """#,
        "InteropControlSample.Android.natives.java": #"""
        // Platforms/Android/Java/dev/stateui/gallery/GalleryNatives.java
        /**
         * What the gallery's own Android views tell its Swift half, each by the number
         * its control was made with. The Swift half answers each, in Host/GalleryNatives.swift.
         */
        final class GalleryNatives {
            private GalleryNatives() {}

            /** A traffic light's lamp was tapped, counted from the top. */
            static native void lampTapped(long control, int lamp);

            /** A rating bar's user chose a rating. */
            static native void rated(long control, double rating);

            /** A cube's surface came, or changed its size in pixels. */
            static native void surfaceReady(long control, Surface surface, int width, int height);

            /** A cube's surface is going: nothing draws into it once this returns. */
            static native void surfaceGone(long control);

            /** A display frame for a cube, while it asks for them. */
            static native void cubeFrame(long control, long nanoseconds);

            /** A map's user tapped it, where the place under the finger is. */
            static native void locationClicked(long control, double latitude, double longitude);

            /** A map's user selected the marker of {@code number}. */
            static native void markerSelected(long control, long number);

            /** A map's user asked for the details of the marker of {@code number}. */
            static native void markerDetails(long control, long number);

            /** The battery said its level, 0 to 1, and whether it charges. */
            static native void batteryChanged(double level, boolean charging);
        }
        """#,
        "InteropControlSample.Android.swift": #"""
        // Platforms/Android/Swift/Host/TrafficLightView.swift
        /// Three lamps in a dark housing, one lit: the gallery's own Java view, dev.stateui.gallery.TrafficLightView, which
        /// knows nothing of StateUI. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
        @MainActor
        final class TrafficLightView: AndroidControl {
            let view: JavaObject

            /// A lamp was tapped; the argument is its index, top to bottom. The light does not switch itself: it reports,
            /// and whoever owns the state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit.
            var signal = TrafficSignal.stop {
                didSet { if signal != oldValue { Java.call(view.reference, Self.setSignal, .int(signal.rawValue)) } }
            }

            private let number: Int64

            private static let viewClass = Java.findClass("dev/stateui/gallery/TrafficLightView")
            private static let make = Java.method(viewClass, "<init>", "(Landroid/content/Context;J)V")
            private static let setSignal = Java.method(viewClass, "setSignal", "(I)V")

            init() {
                number = GalleryControls.reserve()
                view = Java.new(Self.viewClass, Self.make, .object(AndroidHost.context), .long(number))
                Java.call(view.reference, Self.setSignal, .int(signal.rawValue))
                GalleryControls.hold(self, as: number)
            }

            isolated deinit {
                GalleryControls.forget(number)
            }

            /// The view says lamp `index` was tapped.
            /// It reaches here through a native method of the gallery's, GalleryNatives.lampTapped, by this control's number.
            func tapped(_ index: Int) {
                onLampTapped?(index)
            }
        }

        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropControlSample.AppKit.list.swift": #"""
        // Platforms/AppKit/Host/GalleryControls.swift
        /// The gallery's own controls, as this host realizes them.
        ///
        /// The contracts and the Swift halves are shared by every host - see
        /// Sources/Samples/Interop. What each control IS on screen is its view's, and
        /// so is its registration: `register()` at the end of the view's own file.
        /// This is the list of them, and nothing else.
        enum GalleryControls {
            /// Registers every control this host realizes. Said once, before the
            /// application runs.
            @MainActor
            static func register() {
                TrafficLightView.register()
                RatingBarView.register()
                MetalCube3DView.register()
            }
        }
        """#,
        "InteropControlSample.AppKit.swift": #"""
        // Platforms/AppKit/Host/TrafficLightView.swift
        /// Three lamps in a housing, one lit at a time - an ordinary `NSView` that
        /// knows nothing of StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `TrafficLightContract`,
        /// and that registration is the whole bridge. The Swift half is
        /// Sources/Samples/Interop/TrafficLight.swift.
        final class TrafficLightView: NSView {
            /// A lamp was tapped; the argument is its index, top to bottom.
            ///
            /// The control does not switch itself: it reports, and whoever owns the
            /// state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit, as the member number the Swift side sends: stop 0,
            /// caution 1, go 2. Anything else - the initial -1 included - lights
            /// nothing.
            var signal: Int32 = -1 {
                didSet { if signal != oldValue { repaint() } }
            }

            private static let lampColors = [
                NSColor(srgbRed: 0.898, green: 0.282, blue: 0.302, alpha: 1),
                NSColor(srgbRed: 0.961, green: 0.710, blue: 0.275, alpha: 1),
                NSColor(srgbRed: 0.275, green: 0.706, blue: 0.373, alpha: 1),
            ]

            private static let lampSide: CGFloat = 44
            private static let spacing: CGFloat = 10
            private static let padding: CGFloat = 12

            private var lamps: [NSView] = []

            override var isFlipped: Bool { true }

            /// The housing and its three lamps, wired once.
            init() {
                super.init(frame: .zero)

                wantsLayer = true
                layer?.backgroundColor = NSColor(srgbRed: 0.102, green: 0.090, blue: 0.145, alpha: 1).cgColor
                layer?.cornerRadius = 18

                for _ in 0..<3 {
                    let lamp = NSView()
                    lamp.wantsLayer = true
                    lamp.layer?.cornerRadius = Self.lampSide / 2
                    addSubview(lamp)
                    lamps.append(lamp)
                }

                // ONE recognizer on the housing, the lamp read from the click's
                // position - nothing to keep in step with the layout.
                let click = NSClickGestureRecognizer(target: self, action: #selector(clicked(_:)))
                addGestureRecognizer(click)
                repaint()
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) {
                fatalError("TrafficLightView is created in code")
            }

            /// As tall as its three lamps and their padding, and as wide as one.
            override var intrinsicContentSize: NSSize {
                NSSize(
                    width: Self.padding * 2 + Self.lampSide,
                    height: Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2)
            }

            override func layout() {
                super.layout()

                for (index, lamp) in lamps.enumerated() {
                    lamp.frame = NSRect(
                        x: (bounds.width - Self.lampSide) / 2,
                        y: Self.padding + CGFloat(index) * (Self.lampSide + Self.spacing),
                        width: Self.lampSide,
                        height: Self.lampSide)
                }
            }

            /// Which lamp the click landed on, reported - the state decides what is
            /// lit next.
            @objc private func clicked(_ recognizer: NSClickGestureRecognizer) {
                let at = recognizer.location(in: self)

                for (index, lamp) in lamps.enumerated() where lamp.frame.contains(at) {
                    onLampTapped?(index)
                    return
                }
            }

            /// The lit lamp at full color, the others dimmed to embers.
            private func repaint() {
                for (index, lamp) in lamps.enumerated() {
                    let color = Self.lampColors[index]
                    lamp.layer?.backgroundColor = Int32(index) == signal
                        ? color.cgColor
                        : color.withAlphaComponent(0.18).cgColor
                }
            }
        }

        // MARK: - Registration

        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the view once
            /// per element and wires the tap it reports, and `property` puts the
            /// described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in
                        reports.raise(TrafficLightContract.lampTapped, index)
                    }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { view, signal in
                        view.signal = (signal ?? .stop).rawValue
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropControlSample.GTK.swift": #"""
        // Platforms/GTK/Host/TrafficLightWidget.swift
        /// Three lamps in a housing, one lit at a time - a `GtkDrawingArea` that knows nothing of StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
        /// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
        ///
        /// A `GTKControl` is an object holding the widget it shows.
        @MainActor
        final class TrafficLightWidget: GTKControl {
            let widget: UnsafeMutablePointer<GtkWidget>

            /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
            /// and whoever owns the state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit.
            var signal = TrafficSignal.stop {
                didSet { if signal != oldValue { gtk_widget_queue_draw(widget) } }
            }

            private static let lampColors: [(red: Double, green: Double, blue: Double)] = [
                (0.898, 0.282, 0.302), (0.961, 0.710, 0.275), (0.275, 0.706, 0.373),
            ]
            private static let lampSide = 44.0
            private static let spacing = 10.0
            private static let padding = 12.0

            private let click: OpaquePointer

            /// The housing and its three lamps, drawn by cairo, and one click gesture read by where it lands.
            init() {
                widget = gtk_drawing_area_new()
                g_object_ref_sink(widget)
                click = gtk_gesture_click_new()
                let area = UnsafeMutablePointer<GtkDrawingArea>(OpaquePointer(widget))
                gtk_drawing_area_set_content_width(area, Int32(Self.padding * 2 + Self.lampSide))
                gtk_drawing_area_set_content_height(area, Int32(Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2))

                // A C callback carries no context: the control rides along as its data, and lives as long as the widget.
                let me = Unmanaged.passUnretained(self).toOpaque()
                gtk_drawing_area_set_draw_func(area, { _, cairo, width, height, data in
                    nonisolated(unsafe) let cairo = cairo
                    MainActor.assumeIsolated {
                        Unmanaged<TrafficLightWidget>.fromOpaque(data!).takeUnretainedValue()
                            .draw(cairo, width: Double(width), height: Double(height))
                    }
                }, me, nil)

                let released: @convention(c) (OpaquePointer?, Int32, Double, Double, gpointer?) -> Void = { _, _, x, y, data in
                    MainActor.assumeIsolated {
                        Unmanaged<TrafficLightWidget>.fromOpaque(data!).takeUnretainedValue().clicked(x: x, y: y)
                    }
                }
                g_signal_connect_data(
                    UnsafeMutableRawPointer(click), "released", unsafeBitCast(released, to: GCallback.self), me, nil,
                    GConnectFlags(rawValue: 0))
                gtk_widget_add_controller(widget, click)
            }

            isolated deinit {
                gtk_drawing_area_set_draw_func(UnsafeMutablePointer<GtkDrawingArea>(OpaquePointer(widget)), nil, nil, nil)
                gtk_widget_remove_controller(widget, click)
                g_object_unref(widget)
            }

            /// Where lamp `index` stands in a widget `width` wide.
            private func lampCenter(_ index: Int, width: Double) -> (x: Double, y: Double) {
                (width / 2, Self.padding + Self.lampSide / 2 + Double(index) * (Self.lampSide + Self.spacing))
            }

            /// The housing, the lit lamp at full color and the others dimmed to embers.
            private func draw(_ cairo: OpaquePointer?, width: Double, height: Double) {
                let radius = 18.0
                cairo_new_sub_path(cairo)
                cairo_arc(cairo, width - radius, radius, radius, -Double.pi / 2, 0)
                cairo_arc(cairo, width - radius, height - radius, radius, 0, Double.pi / 2)
                cairo_arc(cairo, radius, height - radius, radius, Double.pi / 2, Double.pi)
                cairo_arc(cairo, radius, radius, radius, Double.pi, Double.pi * 3 / 2)
                cairo_close_path(cairo)
                cairo_set_source_rgb(cairo, 0.102, 0.090, 0.145)
                cairo_fill(cairo)

                for (index, color) in Self.lampColors.enumerated() {
                    let center = lampCenter(index, width: width)
                    cairo_arc(cairo, center.x, center.y, Self.lampSide / 2, 0, Double.pi * 2)
                    cairo_set_source_rgba(cairo, color.red, color.green, color.blue, Int32(index) == signal.rawValue ? 1 : 0.18)
                    cairo_fill(cairo)
                }
            }

            /// Which lamp the click landed on, reported - the state decides what is lit next.
            private func clicked(x: Double, y: Double) {
                let width = Double(gtk_widget_get_width(widget))
                for index in Self.lampColors.indices {
                    let center = lampCenter(index, width: width)
                    if abs(x - center.x) <= Self.lampSide / 2, abs(y - center.y) <= Self.lampSide / 2 {
                        onLampTapped?(index)
                        return
                    }
                }
            }
        }

        // MARK: - Registration

        extension TrafficLightWidget {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightWidget in
                    let light = TrafficLightWidget()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    // Handed back typed - a TrafficSignal, not its number.
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropControlSample.UIKit.list.swift": #"""
        // Platforms/UIKit/Host/GalleryControls.swift
        /// The gallery's own controls, as this host realizes them.
        ///
        /// The contracts and the Swift halves are shared by every host - see
        /// Sources/Samples/Interop. What each control IS on screen is its view's, and
        /// so is its registration: `register()` at the end of the view's own file.
        /// This is the list of them, and nothing else.
        enum GalleryControls {
            /// Registers every control this host realizes. Said once, before the
            /// application runs.
            @MainActor
            static func register() {
                TrafficLightView.register()
                RatingBarView.register()
                MetalCube3DView.register()
            }
        }
        """#,
        "InteropControlSample.UIKit.swift": #"""
        // Platforms/UIKit/Host/TrafficLightView.swift
        /// Three lamps in a housing, one lit at a time - an ordinary `UIView` that
        /// knows nothing of StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `TrafficLightContract`,
        /// and that registration is the whole bridge. The Swift half is
        /// Sources/Samples/Interop/TrafficLight.swift.
        final class TrafficLightView: UIView {

            /// A lamp was tapped; the argument is its index, top to bottom.
            ///
            /// The control does not switch itself: it reports, and whoever owns the
            /// state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit, as the member number the Swift side sends: stop 0,
            /// caution 1, go 2. Anything else - the initial -1 included - lights
            /// nothing.
            var signal: Int32 = -1 {
                didSet { if signal != oldValue { repaint() } }
            }

            /// The housing and its three lamps, wired once.
            init() {
                super.init(frame: .zero)

                backgroundColor = UIColor(red: 0.102, green: 0.090, blue: 0.145, alpha: 1)
                layer.cornerRadius = 18

                for _ in 0..<3 {
                    let lamp = UIView()
                    lamp.layer.cornerRadius = Self.lampSide / 2
                    lamp.isUserInteractionEnabled = false
                    addSubview(lamp)
                    lamps.append(lamp)
                }

                // One recognizer on the housing, the lamp read from where the tap lands.
                addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
                repaint()
            }

            /// As tall as its three lamps and their padding, and as wide as one.
            override func sizeThatFits(_ size: CGSize) -> CGSize {
                CGSize(
                    width: Self.padding * 2 + Self.lampSide,
                    height: Self.padding * 2 + Self.lampSide * 3 + Self.spacing * 2)
            }

            /// The lit lamp at full color, the others dimmed to embers.
            private func repaint() {
                for (index, lamp) in lamps.enumerated() {
                    let color = Self.lampColors[index]
                    lamp.backgroundColor = Int32(index) == signal ? color : color.withAlphaComponent(0.18)
                }
            }

        }

        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the view once
            /// per element and wires the tap it reports, and `property` puts the
            /// described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in
                        reports.raise(TrafficLightContract.lampTapped, index)
                    }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { view, signal in
                        view.signal = (signal ?? .stop).rawValue
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropControlSample.Web.javascript": #"""
        // Platforms/Web/Page/traffic-light.js
        // <gallery-traffic-light>: three lamps in a housing, one lit at a time - an element that knows nothing of StateUI.
        // Its `signal` attribute says which lamp is lit, 0 red, 1 amber, 2 green; a tap on a lamp raises `lamptap`, its
        // `detail` the lamp's index top to bottom. It does not switch itself: whoever owns the state decides. The Swift
        // half is Platforms/Web/Host/TrafficLightElement.swift.

        class TrafficLight extends HTMLElement {
          static observedAttributes = ["signal"];

          constructor() {
            super();
            // A housing and three lamp buttons in its shadow root, each raising `lamptap` with its index as it is tapped.
            const shadow = this.attachShadow({ mode: "open" });
            shadow.innerHTML = `<style>
              :host { display: inline-grid; gap: 10px; padding: 12px; border-radius: 16px; background: #1a1725; }
              button { width: 44px; height: 44px; padding: 0; border: 0; border-radius: 50%; cursor: pointer;
                background: var(--lamp); opacity: 0.22; transition: opacity 0.15s ease, box-shadow 0.15s ease; }
              button[aria-pressed="true"] { opacity: 1; box-shadow: 0 0 18px var(--lamp); }
              button:focus-visible { outline: 2px solid white; outline-offset: 2px; }
            </style>`;
            ["#e5484d", "#f5b546", "#46b45f"].forEach((lamp, index) => {
              const button = document.createElement("button");
              button.style.setProperty("--lamp", lamp);
              button.setAttribute("aria-label", ["Red", "Amber", "Green"][index]);
              button.addEventListener("click", () => this.dispatchEvent(new CustomEvent("lamptap", { detail: index })));
              shadow.append(button);
            });
            this.show();
          }

          attributeChangedCallback() {
            this.show();
          }

          show() {
            const lit = Number(this.getAttribute("signal") ?? 0);
            this.shadowRoot.querySelectorAll("button").forEach((lamp, index) => lamp.setAttribute("aria-pressed", String(index === lit)));
          }
        }

        customElements.define("gallery-traffic-light", TrafficLight);
        """#,
        "InteropControlSample.Web.swift": #"""
        // Platforms/Web/Host/TrafficLightElement.swift
        /// Three lamps in a housing, one lit at a time: the gallery's own element, `<gallery-traffic-light>` of
        /// Page/traffic-light.js, which knows nothing of StateUI.
        /// Told what it is through its attributes, heard through the events it raises.
        ///
        /// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
        /// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
        @MainActor
        final class TrafficLightElement: WebControl {
            let element = WebDOMElement(tag: "gallery-traffic-light")

            /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
            /// and whoever owns the state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit.
            var signal = TrafficSignal.stop {
                didSet { if signal != oldValue { element.setAttribute("signal", String(signal.rawValue)) } }
            }

            init() {
                element.setAttribute("signal", String(signal.rawValue))
                element.listen("lamptap", number: { [weak self] index in self?.onLampTapped?(Int(index)) })
            }
        }

        extension TrafficLightElement {
            /// Adds the lamps for `TrafficLightContract`. Said once, before the application runs.
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightElement in
                    let light = TrafficLightElement()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    // The value arrives typed - a TrafficSignal, not its number.
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropControlSample.WinUI.cpp": #"""
        // Platforms/WinUI/Relay/Controls.cpp
        // The gallery's traffic light and rating bar as WinUI elements that know nothing of StateUI: a housing of three
        // lamps drawn with XAML's shapes, and WinUI's own RatingControl.
        // Each function is C++/WinRT behind the C name the Swift half calls, declared in include/CGalleryWinUI.h.

        // The housing and its lamps. A tap is told through the callbacks the Swift half handed over, by the number it made
        // the control with.
        extern "C" GalleryObjectRef gallery_traffic_light_make(int64_t control) {
            try {
                controls::Border housing;
                housing.Background(brush(26, 23, 37));
                housing.CornerRadius(xaml::CornerRadius{18, 18, 18, 18});
                housing.Padding(xaml::Thickness{12, 12, 12, 12});
                housing.HorizontalAlignment(xaml::HorizontalAlignment::Center);
                controls::StackPanel lamps;
                lamps.Spacing(10);
                for (int32_t lamp = 0; lamp < 3; ++lamp) {
                    shapes::Ellipse ellipse;
                    ellipse.Width(44);
                    ellipse.Height(44);
                    ellipse.Fill(brush(lampColors[lamp][0], lampColors[lamp][1], lampColors[lamp][2]));
                    ellipse.Opacity(lamp == 0 ? 1 : 0.18);
                    xaml::Automation::AutomationProperties::SetName(ellipse, lampNames[lamp]);
                    // The light does not switch itself: it reports, and whoever owns the state decides.
                    ellipse.Tapped([control, lamp](auto const &, xaml::Input::TappedRoutedEventArgs const &args) {
                        args.Handled(true);
                        if (callbacks.lampTapped) callbacks.lampTapped(control, lamp);
                    });
                    lamps.Children().Append(ellipse);
                }
                housing.Child(lamps);
                return detach(housing);
            } catch (...) {
                report("making a traffic light");
                return nullptr;
            }
        }

        extern "C" void gallery_traffic_light_set_signal(GalleryObjectRef light, int32_t signal) {
            try {
                auto lamps = as<controls::Border>(light).Child().as<controls::StackPanel>().Children();
                for (uint32_t lamp = 0; lamp < lamps.Size(); ++lamp) {
                    lamps.GetAt(lamp).as<xaml::UIElement>().Opacity(static_cast<int32_t>(lamp) == signal ? 1 : 0.18);
                }
            } catch (...) {
                report("lighting a lamp");
            }
        }
        """#,
        "InteropControlSample.WinUI.swift": #"""
        // Platforms/WinUI/Host/TrafficLightControl.swift
        /// Three lamps in a housing, one lit at a time - a XAML Border of three Ellipses the gallery's relay makes, which
        /// knows nothing of StateUI.
        ///
        /// `register()`, at the end of this file, adds it for `TrafficLightContract`, and that registration is the whole
        /// bridge. The Swift half is Sources/Samples/Interop/TrafficLight.swift.
        @MainActor
        final class TrafficLightControl: WinUIControl {
            // The relay's Border, made by C++/WinRT behind C functions: a WinUIControl is the object holding the element it
            // shows.
            let element: OpaquePointer

            /// A lamp was tapped; the argument is its index, top to bottom. The control does not switch itself: it reports,
            /// and whoever owns the state decides.
            var onLampTapped: ((Int) -> Void)?

            /// Which lamp is lit.
            var signal = TrafficSignal.stop {
                didSet { if signal != oldValue { gallery_traffic_light_set_signal(element, signal.rawValue) } }
            }

            private let number: Int64

            init() {
                // The relay tells a tap by the number the control makes its element with.
                number = GalleryControls.reserve()
                element = gallery_traffic_light_make(number)!
                GalleryControls.hold(self, as: number)
            }

            isolated deinit {
                GalleryControls.forget(number)
                gallery_winui_release(element)
            }

            /// The relay says lamp `index` was tapped.
            func tapped(_ index: Int) {
                onLampTapped?(index)
            }
        }

        // MARK: - Registration

        extension TrafficLightControl {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightControl in
                    let light = TrafficLightControl()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    // Handed back typed - a TrafficSignal, not its number.
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "InteropEventsSample.Android.java": #"""
        // Platforms/Android/Java/dev/stateui/gallery/GalleryActivity.java
        /** The gallery's activity: the host's own, and the battery watched while it lives, for the gallery's own event. */
        public final class GalleryActivity extends StateUIActivity {
            private BroadcastReceiver battery;

            @Override
            protected void onCreate(Bundle state) {
                super.onCreate(state);
                battery = GalleryDevice.watchBattery(this);
            }

            @Override
            protected void onDestroy() {
                unregisterReceiver(battery);
                super.onDestroy();
            }
        }

        // Platforms/Android/Java/dev/stateui/gallery/GalleryDevice.java
        /** What the gallery's own acts and events ask of the device: its log and its battery. */
        final class GalleryDevice {
            private GalleryDevice() {}

            /** Writes `line` to Android's log, where logcat reads it. */
            static void log(String line) {
                Log.i("Gallery", line);
            }

            /** The battery's level, 0 to 1 - 0 where the device has none - and 1 where it charges, else 0. */
            static double[] battery(Context context) {
                return reading(context.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED)));
            }

            /** Tells each change of the battery - the one standing first - until the receiver is unregistered. */
            static BroadcastReceiver watchBattery(Context context) {
                BroadcastReceiver receiver = new BroadcastReceiver() {
                    @Override
                    public void onReceive(Context context, Intent intent) {
                        double[] battery = reading(intent);
                        GalleryNatives.batteryChanged(battery[0], battery[1] != 0);
                    }
                };
                IntentFilter filter = new IntentFilter(Intent.ACTION_BATTERY_CHANGED);
                if (Build.VERSION.SDK_INT >= 33) {
                    context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED);
                } else {
                    context.registerReceiver(receiver, filter);
                }
                return receiver;
            }

            /** A battery status read as `battery` gives it: the level, 0 to 1, and 1 where it charges, else 0. */
            private static double[] reading(Intent status) {
                if (status == null) return new double[] {0, 0};
                int level = status.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
                int scale = status.getIntExtra(BatteryManager.EXTRA_SCALE, -1);
                int state = status.getIntExtra(BatteryManager.EXTRA_STATUS, -1);
                boolean charging = state == BatteryManager.BATTERY_STATUS_CHARGING || state == BatteryManager.BATTERY_STATUS_FULL;
                return new double[] {level >= 0 && scale > 0 ? (double) level / scale : 0, charging ? 1 : 0};
            }
        }

        // Platforms/Android/Java/dev/stateui/gallery/GalleryNatives.java
        /**
         * What the gallery's own Android views tell its Swift half, each by the number
         * its control was made with. The Swift half answers each, in Host/GalleryNatives.swift.
         */
        final class GalleryNatives {
            private GalleryNatives() {}

            /** A traffic light's lamp was tapped, counted from the top. */
            static native void lampTapped(long control, int lamp);

            /** A rating bar's user chose a rating. */
            static native void rated(long control, double rating);

            /** A cube's surface came, or changed its size in pixels. */
            static native void surfaceReady(long control, Surface surface, int width, int height);

            /** A cube's surface is going: nothing draws into it once this returns. */
            static native void surfaceGone(long control);

            /** A display frame for a cube, while it asks for them. */
            static native void cubeFrame(long control, long nanoseconds);

            /** A map's user tapped it, where the place under the finger is. */
            static native void locationClicked(long control, double latitude, double longitude);

            /** A map's user selected the marker of {@code number}. */
            static native void markerSelected(long control, long number);

            /** A map's user asked for the details of the marker of {@code number}. */
            static native void markerDetails(long control, long number);

            /** The battery said its level, 0 to 1, and whether it charges. */
            static native void batteryChanged(double level, boolean charging);
        }
        """#,
        "InteropEventsSample.Android.swift": #"""
        // Platforms/Android/Swift/Host/GalleryEventSources.swift
        /// The gallery's own event on this head: the battery, which the gallery's activity watches while it lives and tells
        /// through GalleryNatives.
        enum GalleryEventSources {
            /// Declares the event the activity's watcher raises. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIEvents.declares(GalleryContract.batteryChanged)
            }

            @MainActor private static var lastSaid: (level: Double, charging: Bool)?

            /// The battery said its level and whether it charges: raised where it changed, and a device with no battery
            /// says nothing.
            @MainActor
            static func report(level: Double, charging: Bool) {
                guard level > 0 else { return }
                guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

                lastSaid = (level, charging)
                StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
            }
        }

        // Platforms/Android/Swift/Host/GalleryNatives.swift
        // The native methods of the gallery's Java views, dev.stateui.gallery.GalleryNatives - found by their JNI names, each
        // called on the UI thread, where Swift's main actor runs.

        @_cdecl("Java_dev_stateui_gallery_GalleryNatives_batteryChanged")
        public func galleryBatteryChanged(
            _ env: UnsafeMutablePointer<JNIEnv?>?, _ owner: jclass?, _ level: jdouble, _ charging: jboolean
        ) {
            MainActor.assumeIsolated { GalleryEventSources.report(level: level, charging: charging != 0) }
        }
        """#,
        "InteropEventsSample.AppKit.swift": #"""
        // Platforms/AppKit/Host/GalleryEventSources.swift
        /// The gallery's own pushes: what this host reports without being asked.
        ///
        /// `GalleryContract` declares each event with what it carries, and every
        /// `HostEvents.on` subscription hears it. A raise nobody hears is an ordinary
        /// answer, so the sources are wired unconditionally.
        ///
        /// THE SPLIT IS THE PLATFORM'S: a desktop with no battery reports nothing at
        /// all, and the sample's own words say so. What is watched here is the power
        /// source, which macOS reports through a run-loop source of its own.
        @MainActor
        enum GalleryEventSources {
            /// What was last said, so an unchanged reading raises nothing - a power
            /// source notifies on far more than a level change.
            private static var lastSaid: (level: Double, charging: Bool)?

            /// Declares what the gallery raises and starts watching. Said once,
            /// before the application runs.
            static func start() {
                // Declared where the source is wired: a handler listening for an
                // event nothing declared is told, once, that it will not hear it.
                StateUIEvents.declares(GalleryContract.batteryChanged)

                // Named in full: a C function pointer carries no context at all, and
                // an unqualified call to a static method captures the type implicitly.
                // The source stands on the main run loop, so the call comes on the
                // main thread.
                let notify: IOPowerSourceCallbackType = { _ in
                    MainActor.assumeIsolated { GalleryEventSources.report() }
                }

                guard let source = IOPSNotificationCreateRunLoopSource(notify, nil)?.takeRetainedValue()
                else { return }

                CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
                report()
            }

            /// Raises the battery's reading, where it has changed and there is one.
            private static func report() {
                let (level, charging) = GalleryActs.battery()

                guard level > 0 else { return }
                guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

                lastSaid = (level, charging)
                StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
            }
        }

        // Platforms/AppKit/main.swift
        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        """#,
        "InteropEventsSample.GTK.swift": #"""
        // Platforms/GTK/Host/GalleryEventSources.swift
        /// The gallery's own pushes, as this host raises them: the battery, as UPower tells it.
        ///
        /// It raises on the UI thread, where GLib tells the signal, and a raise nobody hears is an ordinary answer, so the
        /// source is wired whether or not anything listens.
        enum GalleryEventSources {
            /// The battery as it was last said, so a notice that changed nothing of it raises nothing.
            @MainActor private static var lastSaid: (level: Double, charging: Bool)?

            /// Declares what the host raises and wires its source. Said once, before the application runs.
            @MainActor
            static func start() {
                // A handler listening for an event nothing declared is told, once, that it will not hear it.
                StateUIEvents.declares(GalleryContract.batteryChanged)

                // UPower's display device signals each change of its properties, the battery's among them.
                guard let device = GalleryPower.device else { return }
                // A C callback carries no context; the report is named in full.
                let changed: @convention(c) (OpaquePointer?, OpaquePointer?, OpaquePointer?, gpointer?) -> Void = { _, _, _, _ in
                    MainActor.assumeIsolated { GalleryEventSources.report() }
                }
                g_signal_connect_data(
                    UnsafeMutableRawPointer(device), "g-properties-changed", unsafeBitCast(changed, to: GCallback.self), nil,
                    nil, GConnectFlags(rawValue: 0))
                report()
            }

            @MainActor
            private static func report() {
                let (level, charging) = GalleryPower.battery()
                // Nothing is raised without a battery, nor for a notice that left it as it was.
                guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

                lastSaid = (level, charging)
                StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
            }
        }

        // Platforms/GTK/main.swift
        // Name the gallery to the host, then say what this host answers for it before it runs: the controls it realizes,
        // the acts it performs, and the pushes it reports - each in Host/ beside this file.
        GalleryApp.register()
        // Each control's own register(), at the end of its file: its widget, and any act on it.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        """#,
        "InteropEventsSample.UIKit.swift": #"""
        // Platforms/UIKit/Host/GalleryEventSources.swift
        /// The gallery's own pushes: what this host reports without being asked.
        ///
        /// `GalleryContract` declares each event with what it carries, and every
        /// `HostEvents.on` subscription hears it. A raise nobody hears is an ordinary
        /// answer, so the sources are wired unconditionally.
        ///
        /// THE SPLIT IS THE PLATFORM'S: a device UIKit knows no battery of - the
        /// simulator - reports nothing at all, and the sample's own words say so.
        /// What is watched here is the battery, which UIKit reports through the
        /// notification center once its monitoring is on.
        @MainActor
        enum GalleryEventSources {

                /// Declares what the gallery raises and starts watching. Said once,
                /// before the application runs.
                static func start() {
                    // What the host raises, declared where its source is wired: a handler
                    // listening for an event nothing raises is told so.
                    StateUIEvents.declares(GalleryContract.batteryChanged)

                    UIDevice.current.isBatteryMonitoringEnabled = true
                    for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
                        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                            MainActor.assumeIsolated { report() }
                        })
                    }
                    report()
                }

                /// Raises the battery's reading, where it has changed and there is one.
                private static func report() {
                    let (level, charging) = GalleryActs.battery()

                    guard level > 0 else { return }
                    guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

                    lastSaid = (level, charging)
                    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
                }
            }

        // Platforms/UIKit/main.swift
        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()

        UIKitHost.run()
        """#,
        "InteropEventsSample.Web.javascript": #"""
        // Platforms/Web/Page/gallery-acts.js
        // The gallery's own acts as the page's scripts answer them, and what they tell: the browser's console and its
        // battery, wherever the browser offers it. The Swift half is Platforms/Web/Host/GalleryActs.swift and
        // GalleryEventSources.swift.
        // The page loads this script before the application starts.

        // The battery as two words, its level from 0 to 1 and whether it charges; a browser that says nothing of it - a
        // desktop's mains, Safari, Firefox - answers 0.
        const battery = navigator.getBattery?.().catch(() => null) ?? Promise.resolve(null);
        const said = (power) => (power ? `${power.level} ${power.charging}` : "0 false");

        // A browser that offers its battery - Chrome, Edge - tells it at once and at each change; the others tell nothing.
        battery.then((power) => {
          if (!power) return;
          const tell = () => StateUI.tell("battery", said(power));
          power.addEventListener("levelchange", tell);
          power.addEventListener("chargingchange", tell);
          tell();
        });
        """#,
        "InteropEventsSample.Web.swift": #"""
        // Platforms/Web/Host/GalleryEventSources.swift
        /// The gallery's own pushes, as this host raises them: the battery, as the browser tells the page's scripts.
        enum GalleryEventSources {
            /// Declares what the host raises and wires its source. Said once, before the application runs.
            @MainActor
            static func start() {
                // What the host raises, declared where its source is wired: a handler listening for an event nothing
                // declared is told, once, that it will not hear it.
                StateUIEvents.declares(GalleryContract.batteryChanged)
                StateUIScripts.hear("battery") { words in
                    let (level, charging) = GalleryActs.battery(words)
                    guard level > 0 else { return }
                    StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
                }
            }
        }

        // Platforms/Web/main.swift
        GalleryEventSources.start()
        WebHost.run()
        """#,
        "InteropEventsSample.WinUI.cpp": #"""
        // Platforms/WinUI/Relay/System.cpp
        // The battery as Windows knows it: the power status every desktop reads, and the notices Windows sends as the
        // battery's charge or the power source changes.

        namespace {
            /// Windows' names for the battery's charge and for the power source.
            constexpr GUID batteryPercentage = {0xa7ad8041, 0xb45a, 0x4cae, {0x87, 0xa3, 0xee, 0xcb, 0xb4, 0x68, 0xa9, 0xe1}};
            constexpr GUID powerSource = {0x5d3e9a59, 0xe9d5, 0x4b00, {0xa6, 0xbd, 0xff, 0x34, 0xff, 0x51, 0x65, 0x48}};

            // The function the Swift half handed over: each notice is passed on to it, on a thread of Windows' own.
            void (*told)(void) = nullptr;

            ULONG CALLBACK changed(PVOID, ULONG, PVOID) {
                if (told) told();
                return 0;
            }

            DEVICE_NOTIFY_SUBSCRIBE_PARAMETERS subscription{changed, nullptr};
        }

        // The reading GalleryPower.battery() in the Swift half calls: for the battery act, and after each notice.
        extern "C" void gallery_battery(double *level, bool *charging) {
            try {
                *level = 0;
                *charging = false;
                SYSTEM_POWER_STATUS status{};
                // No system battery, or a charge Windows does not know: nothing to say.
                if (!GetSystemPowerStatus(&status) || (status.BatteryFlag & 128) || status.BatteryLifePercent > 100) return;
                *level = status.BatteryLifePercent / 100.0;
                *charging = status.ACLineStatus == 1;
            } catch (...) {
                report("reading the battery");
            }
        }

        extern "C" void gallery_battery_watch(void (*changedTold)(void)) {
            try {
                told = changedTold;
                for (auto setting : {&batteryPercentage, &powerSource}) {
                    HPOWERNOTIFY handle = nullptr;
                    PowerSettingRegisterNotification(setting, DEVICE_NOTIFY_CALLBACK, &subscription, &handle);
                }
            } catch (...) {
                report("watching the battery");
            }
        }
        """#,
        "InteropEventsSample.WinUI.swift": #"""
        // Platforms/WinUI/Host/GalleryEventSources.swift
        /// The gallery's own pushes, as this host raises them: the battery, as Windows tells it.
        enum GalleryEventSources {
            /// The battery as it was last said, so a notice that changed nothing of it raises nothing.
            @MainActor private static var lastSaid: (level: Double, charging: Bool)?

            /// Declares what the host raises and wires its source. Said once, before the application runs.
            @MainActor
            static func start() {
                // A handler listening for an event nothing declared is told, once, that it will not hear it.
                StateUIEvents.declares(GalleryContract.batteryChanged)

                // The gallery's relay asks Windows for each change of the battery's charge and of the power source
                // (PowerSettingRegisterNotification). A raise nobody hears is an ordinary answer, so it is wired regardless.
                gallery_battery_watch(batteryChanged)
                report()
            }

            @MainActor
            fileprivate static func report() {
                let (level, charging) = GalleryPower.battery()
                // Windows tells more than a level change: no battery, or a reading unchanged, raises nothing.
                guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

                lastSaid = (level, charging)
                StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
            }
        }

        /// What Windows calls as the battery's charge or the power source changes - on a thread of its own, and once as the
        /// watch begins: the report is the main actor's.
        /// It stands outside the main actor, as a closure written inside `start()` would be the main actor's.
        private let batteryChanged: @convention(c) () -> Void = {
            Task { @MainActor in GalleryEventSources.report() }
        }

        // Platforms/WinUI/main.swift
        // Before WinUIHost.run(): the pushes this host raises, their source wired.
        GalleryEventSources.start()
        """#,
        "android.md.acts": #"""
        // Platforms/Android/Swift/Host/GalleryActs.swift
        StateUIActs.add(GalleryContract.log) { line in
            Java.frame { Java.callStatic(Self.device, Self.log, .object(Java.string(line))) }
        }

        // Platforms/Android/Swift/Host/RatingBarView.swift
        // An act on a control is its control's: the place its handle sent is turned back into the control
        // this host made, and the performer is handed that control.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
            // The Java view fades itself, with its own animate().
            bar.flash()
        }
        """#,
        "android.md.applies": #"""
        // Platforms/Android/Swift/Host/RatingBarView.swift
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
            let bar = RatingBarView()
            bar.onRatingChanged = { rating in
                reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            // The stars and the rating come together: a rating stands within the stars, whichever of the two changed.
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
                control.show(
                    rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "android.md.children": #"""
        // Platforms/Android/Swift/Host/GoogleMapView.swift
        StateUIControls.add(MapContract.self, create: { reports in GoogleMapView(reports) }) { map in
            map.property(MapContract.region) { control, region in control.show(region) }
            map.property(MapContract.imagery) { control, imagery in control.show(imagery) }
            map.property(MapContract.showsTraffic) { control, on in control.showTraffic(on ?? false) }
            map.property(MapContract.showsUserLocation) { control, on in control.showUserLocation(on ?? false) }
            map.property(MapContract.isZoomEnabled) { control, on in control.allow(zooms: on ?? true) }
            map.property(MapContract.isScrollEnabled) { control, on in control.allow(scrolls: on ?? true) }
            map.declares(MapContract.locationClicked)
            map.children(
                MapMarkerContract.self,
                properties: TextElementContract.text, MapMarkerContract.subtitle, MapMarkerContract.location,
                MapMarkerContract.role,
                events: MapMarkerContract.selected, MapMarkerContract.detailsClicked
            ) { control, markers in
                control.show(markers)
            }
        }
        """#,
        "android.md.control": #"""
        // Platforms/Android/Swift/Host/TrafficLightView.swift
        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, as the library loads.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "android.md.event": #"""
        // Platforms/Android/Swift/Host/GalleryEventSources.swift
        /// Declares the event the activity's watcher raises. Said once, as the library loads.
        @MainActor
        static func register() {
            StateUIEvents.declares(GalleryContract.batteryChanged)
        }

        @MainActor private static var lastSaid: (level: Double, charging: Bool)?

        /// The battery said its level and whether it charges: raised where it changed, and a device with no battery
        /// says nothing.
        @MainActor
        static func report(level: Double, charging: Bool) {
            guard level > 0 else { return }
            guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

            lastSaid = (level, charging)
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
        """#,
        "android.md.head": #"""
        // Platforms/Android/Swift/GalleryAndroid.swift
        import GalleryUI
        import StateUI
        import StateUIAndroid

        // What Android calls as it loads this library, on the UI thread: the application is named to the host, this head
        // says what it answers for the application - the controls it realizes, the acts it performs, the events it raises,
        // each in Host/ beside this file - and the host registers the native methods its activity calls.
        @_cdecl("JNI_OnLoad")
        public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
            MainActor.assumeIsolated {
                GalleryApp.register()
                GalleryControls.register()
                GalleryActs.register()
                GalleryEventSources.register()
            }
            return AndroidHost.load(machine)
        }
        """#,
        "appkit.md.acts": #"""
        // Platforms/AppKit/Host/GalleryActs.swift
        // A performer is handed the arguments its act declares and answers
        // the values it declares.
        StateUIActs.add(GalleryContract.log) { line in
            Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
        }

        StateUIActs.add(GalleryContract.batteryLevel) {
            battery()
        }
        """#,
        "appkit.md.applies": #"""
        // Platforms/AppKit/Host/RatingBarView.swift
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
            let bar = RatingBarView()

            // A tapped star is the USER's change: it lands on the state the
            // value is carried in, and raises the event with it - so an
            // application hears it once, whether it holds the rating in a
            // state or in a handler.
            bar.onRatingChanged = { rating in
                reports.report(
                    RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            // The stars and the rating come together: a rating stands within
            // the stars, whichever of the two changed.
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { view, values in
                view.show(
                    rating: values[RatingBarContract.rating] ?? 0,
                    of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "appkit.md.control": #"""
        // Platforms/AppKit/Host/TrafficLightView.swift
        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the view once
            /// per element and wires the tap it reports, and `property` puts the
            /// described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in
                        reports.raise(TrafficLightContract.lampTapped, index)
                    }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { view, signal in
                        view.signal = (signal ?? .stop).rawValue
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "appkit.md.controlAct": #"""
        // Platforms/AppKit/Host/RatingBarView.swift
        // An act on one bar: the place its handle sent is turned back into the
        // view this host made, and the performer is handed that view.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
            bar.flash()
        }
        """#,
        "appkit.md.controls": #"""
        // Platforms/AppKit/Host/GalleryControls.swift
        /// The gallery's own controls, as this host realizes them.
        ///
        /// The contracts and the Swift halves are shared by every host - see
        /// Sources/Samples/Interop. What each control IS on screen is its view's, and
        /// so is its registration: `register()` at the end of the view's own file.
        /// This is the list of them, and nothing else.
        enum GalleryControls {
            /// Registers every control this host realizes. Said once, before the
            /// application runs.
            @MainActor
            static func register() {
                TrafficLightView.register()
                RatingBarView.register()
                MetalCube3DView.register()
            }
        }
        """#,
        "appkit.md.declares": #"""
        // Platforms/AppKit/Host/GalleryEventSources.swift
        // Declared where the source is wired: a handler listening for an
        // event nothing declared is told, once, that it will not hear it.
        StateUIEvents.declares(GalleryContract.batteryChanged)
        """#,
        "appkit.md.event": #"""
        // Platforms/AppKit/Host/GalleryEventSources.swift
        let notify: IOPowerSourceCallbackType = { _ in
            MainActor.assumeIsolated { GalleryEventSources.report() }
        }

        guard let source = IOPSNotificationCreateRunLoopSource(notify, nil)?.takeRetainedValue()
        else { return }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)

        /// Raises the battery's reading, where it has changed and there is one.
        private static func report() {
            let (level, charging) = GalleryActs.battery()

            guard level > 0 else { return }
            guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

            lastSaid = (level, charging)
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
        """#,
        "appkit.md.head": #"""
        // Platforms/AppKit/main.swift
        import GalleryUI
        import StateUI
        import StateUIAppKit

        GalleryApp.register()

        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()

        AppKitHost.run()
        """#,
        "gtk.md.acts": #"""
        // Platforms/GTK/Host/GalleryActs.swift
        // A performer is handed the arguments its act declares and answers the values it declares.
        // GLib's own log, where journalctl reads it.
        StateUIActs.add(GalleryContract.log) { line in
            g_log_default_handler("Gallery", STATEUI_LOG_LEVEL_MESSAGE, line, nil)
        }

        // Platforms/GTK/Host/RatingBarWidget.swift
        // An act on one bar: the place its handle sent is turned back into the control this host made.
        // The performer is handed that control, and flash() dims it and brings it back with libadwaita's animation.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarWidget.self) { bar in
            bar.flash()
        }
        """#,
        "gtk.md.applies": #"""
        // Platforms/GTK/Host/RatingBarWidget.swift
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarWidget in
            let bar = RatingBarWidget()
            // A tapped star is the USER's change: it lands on the state the value is carried in, and raises the event
            // with it.
            bar.onRatingChanged = { rating in
                reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            // The stars and the rating come together: a rating stands within the stars, whichever of the two changed.
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
                control.show(
                    rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "gtk.md.control": #"""
        // Platforms/GTK/Host/TrafficLightWidget.swift
        extension TrafficLightWidget {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightWidget in
                    let light = TrafficLightWidget()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    // Handed back typed - a TrafficSignal, not its number.
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "gtk.md.event": #"""
        // Platforms/GTK/Host/GalleryEventSources.swift
        /// Declares what the host raises and wires its source. Said once, before the application runs.
        @MainActor
        static func start() {
            // A handler listening for an event nothing declared is told, once, that it will not hear it.
            StateUIEvents.declares(GalleryContract.batteryChanged)

            // UPower's display device signals each change of its properties, the battery's among them.
            guard let device = GalleryPower.device else { return }
            // A C callback carries no context; the report is named in full.
            let changed: @convention(c) (OpaquePointer?, OpaquePointer?, OpaquePointer?, gpointer?) -> Void = { _, _, _, _ in
                MainActor.assumeIsolated { GalleryEventSources.report() }
            }
            g_signal_connect_data(
                UnsafeMutableRawPointer(device), "g-properties-changed", unsafeBitCast(changed, to: GCallback.self), nil,
                nil, GConnectFlags(rawValue: 0))
            report()
        }

        @MainActor
        private static func report() {
            let (level, charging) = GalleryPower.battery()
            // Nothing is raised without a battery, nor for a notice that left it as it was.
            guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

            lastSaid = (level, charging)
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
        """#,
        "gtk.md.head": #"""
        // Platforms/GTK/main.swift
        import GalleryUI
        import StateUI
        import StateUIGTK
        import StateUIWebViewGTK

        // Name the gallery to the host, then say what this host answers for it before it runs: the controls it realizes,
        // the acts it performs, and the pushes it reports - each in Host/ beside this file.
        GalleryApp.register()
        // Each control's own register(), at the end of its file: its widget, and any act on it.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        // The backends the Gallery shows a library element through: the web view, over WebKitGTK.
        GTKWebViewBackend.register()
        // Then GTK holds this thread until the last window closes.
        GTKHost.run()
        """#,
        "uikit.md.acts": #"""
        // Platforms/UIKit/Host/GalleryActs.swift
        StateUIActs.add(GalleryContract.log) { line in
            Logger(subsystem: "dev.stateui.gallery", category: "Gallery").notice("\(line, privacy: .public)")
        }

        StateUIActs.add(GalleryContract.batteryLevel) {
            battery()
        }

        // Platforms/UIKit/Host/RatingBarView.swift
        // An act on one bar: the place its handle sent is turned back into the
        // view this host made, and the performer is handed that view.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarView.self) { bar in
            bar.flash()
        }
        """#,
        "uikit.md.applies": #"""
        // Platforms/UIKit/Host/RatingBarView.swift
        // The bar, added for its contract: its stars and its rating put on it together, a tapped star reported.
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarView in
            let bar = RatingBarView()

            // A tapped star is the USER's change: it lands on the state the
            // value is carried in, and raises the event with it - so an
            // application hears it once, whether it holds the rating in a
            // state or in a handler.
            bar.onRatingChanged = { rating in
                reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            // The stars and the rating come together: a rating stands within
            // the stars, whichever of the two changed.
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { view, values in
                view.show(
                    rating: values[RatingBarContract.rating] ?? 0,
                    of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "uikit.md.control": #"""
        // Platforms/UIKit/Host/TrafficLightView.swift
        extension TrafficLightView {
            /// Adds the light for `TrafficLightContract`: `create` makes the view once
            /// per element and wires the tap it reports, and `property` puts the
            /// described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightView in
                    let light = TrafficLightView()
                    light.onLampTapped = { index in
                        reports.raise(TrafficLightContract.lampTapped, index)
                    }
                    return light
                }) { light in
                    light.property(TrafficLightContract.signal) { view, signal in
                        view.signal = (signal ?? .stop).rawValue
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "uikit.md.event": #"""
        // Platforms/UIKit/Host/GalleryEventSources.swift
        /// Declares what the gallery raises and starts watching. Said once,
        /// before the application runs.
        static func start() {
            // What the host raises, declared where its source is wired: a handler
            // listening for an event nothing raises is told so.
            StateUIEvents.declares(GalleryContract.batteryChanged)

            UIDevice.current.isBatteryMonitoringEnabled = true
            for name in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                    MainActor.assumeIsolated { report() }
                })
            }
            report()
        }

        /// Raises the battery's reading, where it has changed and there is one.
        private static func report() {
            let (level, charging) = GalleryActs.battery()

            guard level > 0 else { return }
            guard lastSaid?.level != level || lastSaid?.charging != charging else { return }

            lastSaid = (level, charging)
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
        """#,
        "uikit.md.head": #"""
        // Platforms/UIKit/main.swift
        import GalleryUI
        import StateUI
        import StateUIUIKit

        GalleryApp.register()

        // What this host answers for the application, said before it runs: the
        // controls it realizes, the acts it performs, and the pushes it reports. Each
        // lives in Host/ beside this file.
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()

        UIKitHost.run()
        """#,
        "web.md.acts": #"""
        // Platforms/Web/Host/GalleryActs.swift
        StateUIActs.add(GalleryContract.log) { line in
            _ = try await StateUIScripts.call("log", line)
        }

        // Platforms/Web/Host/GalleryEventSources.swift
        StateUIScripts.hear("battery") { words in
            let (level, charging) = GalleryActs.battery(words)
            guard level > 0 else { return }
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }
        """#,
        "web.md.applies": #"""
        // Platforms/Web/Host/RatingBarElement.swift
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarElement in
            let bar = RatingBarElement()
            // A tapped star is the USER's change: it lands on the state the value is carried in, and raises the event
            // with it.
            bar.onRatingChanged = { rating in
                reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            // The stars and the rating come together: a rating stands within the stars, whichever of the two changed.
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
                control.show(
                    rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "web.md.children": #"""
        // Platforms/Web/Host/GoogleMapElement.swift
        StateUIControls.add(MapContract.self, create: { reports in GoogleMapElement(reports) }) { map in
            map.property(MapContract.region) { control, region in control.show(region) }
            map.property(MapContract.imagery) { control, imagery in control.show(imagery) }
            map.property(MapContract.showsTraffic) { control, on in control.set("traffic", on ?? false) }
            map.property(MapContract.showsUserLocation) { control, on in control.set("user-location", on ?? false) }
            map.property(MapContract.isZoomEnabled) { control, on in control.set("no-zoom", on == false) }
            map.property(MapContract.isScrollEnabled) { control, on in control.set("no-scroll", on == false) }
            map.declares(MapContract.locationClicked)
            map.children(
                MapMarkerContract.self,
                properties: TextElementContract.text, MapMarkerContract.subtitle, MapMarkerContract.location,
                MapMarkerContract.role,
                events: MapMarkerContract.selected, MapMarkerContract.detailsClicked
            ) { control, markers in
                control.show(markers)
            }
        }
        """#,
        "web.md.control": #"""
        // Platforms/Web/Host/WebGLCube3DView.swift
        /// A cube drawn by WebGL 2 in the page: the gallery's own element, `<gallery-cube3d>` of Page/cube3d.js, which knows
        /// nothing of StateUI - told what it is through its attributes. The Swift half is Sources/Samples/Interop/Cube3D.swift.
        @MainActor
        final class WebGLCube3DView: WebControl {
            let element = WebDOMElement(tag: "gallery-cube3d")

            /// How long the cube's edge is, as a share of the element.
            var cubeSize = 0.6 {
                didSet { if cubeSize != oldValue { element.setAttribute("size", String(cubeSize)) } }
            }

            /// Which color it is painted, as the element reads it: the vocabulary's member number.
            var color = CubeColor.teal {
                didSet { if color != oldValue { element.setAttribute("color", String(color.rawValue)) } }
            }

            /// Whether it turns. Stopped, it holds the angle it had.
            var isSpinning = true {
                didSet { if isSpinning != oldValue { element.setAttribute("spinning", isSpinning ? "" : nil) } }
            }

            init() {
                element.setAttribute("size", String(cubeSize))
                element.setAttribute("color", String(color.rawValue))
                element.setAttribute("spinning", "")
            }
        }

        extension WebGLCube3DView {
            /// Adds the cube for `Cube3DContract`. Said once, before the application runs.
            static func register() {
                StateUIControls.add(Cube3DContract.self, create: { _ in WebGLCube3DView() }) { cube in
                    cube.property(Cube3DContract.size) { control, size in control.cubeSize = size ?? 0.6 }
                    cube.property(Cube3DContract.color) { control, color in control.color = color ?? .teal }
                    cube.property(Cube3DContract.isSpinning) { control, spinning in control.isSpinning = spinning ?? true }
                }
            }
        }
        """#,
        "web.md.head": #"""
        // Platforms/Web/main.swift
        import GalleryUI
        import StateUI
        import StateUIWeb

        // Name the application to the host, then say what this host answers for it
        // before it runs - the controls it realizes, the acts it performs and the
        // pushes it reports, each in Host/ beside this file, their scripts in Page/ -
        // and show it in the page; the browser calls it from then on.
        GalleryApp.register()
        GalleryControls.register()
        GalleryActs.register()
        GalleryEventSources.start()
        WebHost.run()
        """#,
        "winui.md.acts": #"""
        // Platforms/WinUI/Host/GalleryActs.swift
        // The log needs no relay: Swift calls Win32 itself - OutputDebugStringW, which a debugger reads.
        StateUIActs.add(GalleryContract.log) { line in
            line.withCString(encodedAs: UTF16.self) { OutputDebugStringW($0) }
        }

        // Platforms/WinUI/Host/RatingBarControl.swift
        // An act on one bar: the place its handle sent is turned back into the control this host made.
        StateUIActs.add(RatingBarContract.flash, on: RatingBarControl.self) { bar in
            // A Storyboard in the relay fades the bar's opacity down and back, twice.
            bar.flash()
        }
        """#,
        "winui.md.applies": #"""
        // Platforms/WinUI/Host/RatingBarControl.swift
        // The bar, made once per element, reporting the rating its user chooses; its stars and its rating taken together.
        StateUIControls.add(RatingBarContract.self, create: { reports -> RatingBarControl in
            let bar = RatingBarControl()
            bar.onRatingChanged = { rating in
                reports.report(RatingBarContract.rating, rating, as: RatingBarContract.ratingChanged)
            }
            return bar
        }) { bar in
            bar.applies(RatingBarContract.maximum, RatingBarContract.rating) { control, values in
                control.show(
                    rating: values[RatingBarContract.rating] ?? 0, of: Int(values[RatingBarContract.maximum] ?? 5))
            }
            bar.declares(RatingBarContract.ratingChanged)
        }
        """#,
        "winui.md.control": #"""
        // Platforms/WinUI/Host/TrafficLightControl.swift
        extension TrafficLightControl {
            /// Adds the light for `TrafficLightContract`: `create` makes the control once per element and wires the tap it
            /// reports, and `property` puts the described signal on it. Said once, before the application runs.
            @MainActor
            static func register() {
                StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightControl in
                    let light = TrafficLightControl()
                    light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
                    return light
                }) { light in
                    // Handed back typed - a TrafficSignal, not its number.
                    light.property(TrafficLightContract.signal) { control, signal in
                        control.signal = signal ?? .stop
                    }
                    light.declares(TrafficLightContract.lampTapped)
                }
            }
        }
        """#,
        "winui.md.event": #"""
        // Platforms/WinUI/Host/GalleryEventSources.swift
        /// Declares what the host raises and wires its source. Said once, before the application runs.
        @MainActor
        static func start() {
            // A handler listening for an event nothing declared is told, once, that it will not hear it.
            StateUIEvents.declares(GalleryContract.batteryChanged)

            // The gallery's relay asks Windows for each change of the battery's charge and of the power source
            // (PowerSettingRegisterNotification). A raise nobody hears is an ordinary answer, so it is wired regardless.
            gallery_battery_watch(batteryChanged)
            report()
        }

        @MainActor
        fileprivate static func report() {
            let (level, charging) = GalleryPower.battery()
            // Windows tells more than a level change: no battery, or a reading unchanged, raises nothing.
            guard level > 0, lastSaid?.level != level || lastSaid?.charging != charging else { return }

            lastSaid = (level, charging)
            StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
        }

        /// What Windows calls as the battery's charge or the power source changes - on a thread of its own, and once as the
        /// watch begins: the report is the main actor's.
        /// It stands outside the main actor, as a closure written inside `start()` would be the main actor's.
        private let batteryChanged: @convention(c) () -> Void = {
            Task { @MainActor in GalleryEventSources.report() }
        }
        """#,
        "winui.md.head": #"""
        // Platforms/WinUI/main.swift
        import GalleryUI
        import StateUI
        import StateUIWebViewWinUI
        import StateUIWinUI

        // Name the application to the host, then say what this host answers for it before it runs: the controls it realizes,
        // the acts it performs, and the pushes it reports - each in Host/ beside this file, the elements made by the gallery's
        // relay in Relay/. Then hand WinUI this thread until the last window closes.
        GalleryApp.register()
        // Before WinUIHost.run(): every control - RatingBarControl.register() among them - and every act.
        GalleryControls.register()
        GalleryActs.register()
        // Before WinUIHost.run(): the pushes this host raises, their source wired.
        GalleryEventSources.start()
        // The backends the Gallery shows a library element through: the web view, over WebView2.
        WinUIWebViewBackend.register()
        WinUIHost.run(linkSchemes: ["stateui-gallery"])
        """#,
    ]
}
#else
extension Listings {
    /// No host's code: a build for none shows none.
    fileprivate static let ofHosts: [String: String] = [:]
}
#endif
