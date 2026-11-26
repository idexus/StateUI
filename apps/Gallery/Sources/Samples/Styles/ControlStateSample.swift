import StateUI

/// States written on the control itself, and the list of them being the
/// control's own.
struct ControlStateSample: SampleContent, ExampleContent {
    // listing: ControlStateSample
    @State private var enabled = true
    @State private var presses = 0
    @State private var entered = "Normal"

    /// How big the button is drawn, and what the state handler moves. DRIVEN:
    /// the button's scale is read off this state on the host's own frames, so
    /// the handler has nothing to aim at and no render carries the movement.
    @State private var press = 1.0
    // listing: end

    static let id = "control-states"
    static let title = "Control states"
    static let summary = "What a control looks like while it is held down, disabled or chosen."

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
                // and .on - which is a Switch's - does not compile.
                Button(enabled ? "Hold me" : "Disabled")
                    .scale($press)
                    .controlState(.pressed) { $0.background(Palette.brand) }
                    .controlState(.disabled) { $0
                        .background(Palette.outline)
                        .textColor(Palette.disabled)
                    }
                    // The color is a setter, which travels under the button's
                    // own motion. The scale is DRIVEN by `press`: the handler
                    // sends the state there over 90ms, and the button follows it.
                    .onControlStateChanged { state in
                        entered = state.name
                        $press.journey.move(to: state == .pressed ? 0.94 : 1, .eased(.milliseconds(90)))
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

            Switch("Enabled", isOn: $enabled)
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
        Text("Hold each button down: the left crosses to its pressed color, the right arrives at it. "
            + "Turn Enabled off for the disabled look.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
