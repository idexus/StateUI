import StateUI

/// The accessible meaning and stable external identity of a StateUI view.
struct SemanticsSample: SampleContent, ExampleContent {
    // listing: SemanticsSample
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
    // listing: end

    static let id = "semantics"
    static let title = "Semantics"
    static let summary = "What a view says about itself - to a screen reader, and to whatever drives the app."

    // listing: SemanticsSample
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
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Two jobs, and they do not stand in for one another. "
                + "`.accessibilityLabel` and `.accessibilityHint` are what a screen reader "
                + "SAYS: the first names the control - a button's words name it, shown or not, "
                + "until a label says otherwise - the second says what using it does. "
                + "`.accessibilityRole` and `.accessibilityValue` say what a view made of "
                + "parts is and holds: the stars are one adjustable rating, not five pictures, "
                + "which a reader steps (`.onAccessibilityAdjusted`) and clears (`.accessibilityAction`). "
                + "`.accessibilityHeading` marks a view as a heading, which is how a "
                + "user moves through a long page. `.accessibilityIdentifier` is a handle nobody "
                + "hears - it is what a UI test, a script or an agent driving the "
                + "application asks the platform to find.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Every control on this page carries one: the two buttons answer to "
                + "`semantics.picture` and `semantics.described`. An id is worth having "
                + "wherever something outside the application has to find a control, and "
                + "it has to stay the same between renders - one that moves with the "
                + "state is one nothing can wait for.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Turn the first switch off and the description is taken off the control it "
                + "was on, rather than a second button being drawn: a property that goes "
                + "away is cleared back to the host's native default. To hear any of it, turn on "
                + "the platform's screen reader - VoiceOver on Apple, TalkBack on "
                + "Android, Narrator on Windows, Orca on GNOME - and touch the two "
                + "buttons in turn.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The other two switches say a heading and a picture's presence again while "
                + "the page shows: the screen reader meets the title as a heading, and the "
                + "Home picture, as they turn.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
