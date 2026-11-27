import StateUI

/// Parameters of two axes: the hand turns a run of cards while a switch fans
/// them out, and each axis travels on its own.
struct LayoutParametersSample: SampleContent, ExampleContent {
    static let id = "layoutParameters"
    static let title = "LayoutParameters"
    static let summary = "Parameters of two axes - the hand turns the cards while a switch fans them out."

    // listing: LayoutParametersSample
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
        let icon: PlatformIcon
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
    // listing: end

    // The cards are turned by a scroller of their own, so the example is not
    // put in a second one.
    static let scrolls = false

    // And it takes the whole cell: the arc wants the room.
    static let fills = true

    // listing: LayoutParametersSample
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
            .horizontalAlignment(.center)
            .gridRow(1)
        }
        .rows(.fill, .automatic)
        .rowSpacing(10)
        // THE LAW `deal` TRAVELS UNDER, wherever it is shown.
        .motionLaw(.eased(.milliseconds(600)), for: $deal)
    }

    /// The cards, placed from both axes of the parameters.
    private var cards: some View {
        MotionLayout(Array(Self.cards.indices), parameters: $deal) { index in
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

                    Image(.platform(card.icon))
                        .width(31)
                        .height(31)
                        .horizontalAlignment(.center)
                        .verticalAlignment(.center)
                }
                .width(56)
                .height(56)
                .horizontalAlignment(.center)

                Text(card.name)
                    .fontSize(18)
                    .fontWeight(.bold)
                    .textColor(Palette.onBrand)
                    .horizontalAlignment(.center)
            }
            .spacing(10)
            .verticalAlignment(.center)
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The parameters are a `LayoutParameters` of two axes: `turn`, the card at the front, and "
                + "`spread`, how far the pile is fanned out. Swipe to turn the cards, and switch "
                + "`Fan out` while they still move: each axis travels on its own under the law declared "
                + "for the parameters, `.motionLaw(_:for:)`, so neither cuts the other short.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("`.interaction(.value($deal.turn, gesture:))` gives the hand the turn alone and rests it "
                + "on a card whatever the spread does. The switch writes one axis, `deal.spread`; the "
                + "arithmetic is handed both as they stand each frame.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
