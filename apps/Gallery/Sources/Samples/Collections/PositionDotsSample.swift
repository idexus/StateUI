import StateUI

/// Dots marking a place in a sequence: their shape, their room, their cap and a lone one.
struct PositionDotsSample: SampleContent, ExampleContent {
    // listing: PositionDotsSample
    @State private var step = 0
    @State private var cap = 5.0
    @State private var room = 10.0
    // listing: end

    static let id = "positionDots"
    static let title = "PositionDots"
    static let summary = "A place in a sequence, drawn as dots - with or without a run of cards."

    // listing: PositionDotsSample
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
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The usual home for one is under a CarouselView. Both take a `position`, so "
                + "one @State joins them - which is also what makes a PositionDots useful "
                + "on its own, as above.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Nothing about it is the user's to change: `position` is told to it, as a "
                + "value or as a state's binding, `$page`, which the row only reads - built "
                + "again as it changes.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Given the items, a row draws each one's own mark - a letter, a picture - "
                + "in place of a dot, and takes its count from them: the current mark stands "
                + "whole, the others faded.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`spacing` is the room between the marks, whatever size they are; "
                + "until it is said, the dots' size is that room too.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`maximumVisible` is a ceiling on the DOTS: both rows above say "
                + "`count(12)`, and only the number drawn moves as the stepper does - "
                + "which is what keeps a long sequence's dots a readable width.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`hidesForSingleItem` is true by default, which is why the dots over a "
                + "ONE-item list draws nothing at all: a lone dot says nothing about where "
                + "the user is. The two columns above are those same one-item dots, "
                + "both ways round.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
