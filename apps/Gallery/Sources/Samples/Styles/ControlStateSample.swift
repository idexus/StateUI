import StateUI

/// States written on the control itself, and the list of them being the
/// control's own.
struct ControlStateSample: SampleContent, ExampleContent {
    // listing: ControlStateSample
    @State private var enabled = true
    @State private var presses = 0
    @State private var entered = "Normal"

    /// How big the hint beside the buttons is drawn: a press sends it up and
    /// back through its channel, and the hint shows each frame of it.
    @State private var hintScale = 1.0
    // listing: end

    static let id = "control-states"
    static let title = "Control states"
    static let summary = "What a control looks like while the pointer is over it, while it is pressed, or disabled."

    // listing: ControlStateSample keep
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
                Button(enabled ? "Hold me" : "Disabled")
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
                    .onClicked { presses += 1 }

                // THE SAME STATES, ARRIVING, so the two can be held down side by
                // side: a control state travels under the control's own motion, and
                // `.motionLaw(.none)` is what none of it looks like.
                Button(enabled ? "Hold me too" : "Disabled")
                    .motionLaw(.none)
                    .controlState(.pressed) { $0.background(Palette.brand) }
                    .controlState(.disabled) { $0
                        .background(Palette.outline)
                        .textColor(Palette.disabled)
                    }
                    .onClicked { presses += 1 }
            }
            // The switch below enables the pair as one branch, through its
            // state: each button takes its disabled look from the branch.
            .isEnabled($enabled)
            .spacing(12)
            .horizontalAlignment(.center)

            Text("Hint")
                .scale($hintScale)
                .horizontalAlignment(.center)

            Toggle("Enabled", isOn: $enabled).kind(.switch)
                .accessibilityIdentifier("control-states.enabled")
                .horizontalAlignment(.center)

            Text("entered \(entered) · pressed \(presses) times")
                .fontSize(13)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Hold each button down: the left shrinks and crosses to its pressed color, the right arrives at "
            + "it; the hint pulses once a press. Turn Enabled off for the disabled look.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
