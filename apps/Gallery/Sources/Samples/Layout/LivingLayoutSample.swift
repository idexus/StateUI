import StateUI

/// A layout whose children travel to their new places when the layout changes.
struct LivingLayoutSample: SampleContent, ExampleContent {
    static let id = "livingLayout"
    static let title = "A layout that moves"
    static let summary = "Insert, remove or reorder, and everything else slides to its new place."

    var examples: [Example] {
        [Example(self), Example(GrowingWords())]
    }

    // listing: LivingLayoutSample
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
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Add a row and the ones under it SLIDE down; remove one and "
                + "they close up; shuffle and they cross past each other. The "
                + "example says nothing about animation: it writes "
                + "`rows.insert(…)`, and the layout works out where everything "
                + "belongs the same way it would if nothing moved.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Springy rows gives every row of the stack a body: it comes onto its new place on a spring, a "
                + "little past it and back, where the rows otherwise slide under the layout's own motion.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The grid is the same thing one level up. Its columns change "
                + "width, so every child gets a new place - and a place a child "
                + "is given is somewhere it travels to. A view that ARRIVES "
                + "fades in; one that leaves goes at once and the gap closes "
                + "behind it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A layout's own SIZE changing is different, and deliberately: "
                + "drag the window and the children track it exactly, because a "
                + "resize is something a user is doing rather than something "
                + "the interface decided.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}

/// Words that change while their box travels: they show at once, laid out
/// where the box is going, the box growing its own size around them.
private struct GrowingWords: ExampleContent {
    // listing: GrowingWords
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
    // listing: end

    var notes: (any View)? {
        Text("Turn a switch on or off: the new words show at once, laid out where their box is going.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
