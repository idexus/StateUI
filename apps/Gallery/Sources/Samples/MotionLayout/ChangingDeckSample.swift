import StateUI

/// A deck that changes where its parameters stand: cards join, leave, change
/// places and spread, and each travels from where it was shown.
struct ChangingDeckSample: SampleContent, ExampleContent {
    static let id = "changingDeck"
    static let title = "A deck that changes"
    static let summary = "Cards join, leave and change places - each travels from where it was; one pulled up flies out."

    // listing: ChangingDeckSample
    /// One card: its name, which is its identity, its color and its icon.
    struct Card: Hashable {
        let name: String
        let color: Color
        let icon: Icon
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
    @State(motion: .eased(.milliseconds(400))) private var turn = 1.0

    /// Whether the cards fan out or stand in a pile: read in the body, so a
    /// change is a new description of the layout, and so is the hand's unit.
    @State private var spread = false

    /// Whether moving between cards is slow, and whether the cards reaching
    /// new places bounce: two motions, each switched alone.
    @State private var slowTurn = false
    @State private var bouncy = false
    // listing: end

    // The cards are turned by the hand of their own, so the example is not put
    // in a second scroller.
    static let scrolls = false

    // And it takes the whole cell: the fan wants the room.
    static let fills = true

    // listing: ChangingDeckSample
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
                Button("Add").onClicked {
                    if let next { cards.append(next) }
                }

                // A CARD COMES IN AT THE FRONT: it fades in where the front
                // card stood, and the others move aside - the parameters stay
                // where they were, so the new card is the one at the front.
                Button("Insert").onClicked {
                    if let next { cards.insert(next, at: min(front, cards.count)) }
                }

                // THE FRONT CARD LEAVES: at once, the others closing up, and
                // the card behind it comes to the front.
                Button("Remove").onClicked { try remove(cards[front].name) }
            }
            .spacing(8)
            .horizontalAlignment(.center)
            .gridRow(1)

            HStack {
                // A NEW ORDER: each card slides from where it stood.
                Button("Reverse").onClicked { cards.reverse() }

                SwitchRow("Spread", $spread)
            }
            .spacing(16)
            .horizontalAlignment(.center)
            .gridRow(2)

            // Each switch changes one motion: the turn between cards, or the
            // cards reaching new places - the other stays as it was.
            HStack {
                SwitchRow("Slow turn", $slowTurn)
                    // THE TURN'S LAW IS ITS STATE'S: set on the state, it moves the
                    // next turn that way.
                    .onChanged(slowTurn) {
                        try $turn.journey.setMotion(.eased(.milliseconds(slowTurn ? 1600 : 400)))
                    }
                SwitchRow("Bouncy cards", $bouncy)
            }
            .spacing(16)
            .horizontalAlignment(.center)
            .gridRow(3)
        }
        .rows(.fill, .automatic, .automatic, .automatic)
        .rowSpacing(10)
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

        return MotionLayout(cards, id: \.name, parameters: $turn) { card in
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
                $turn, input: fanned ? .translation(.horizontal, unit: .frontItem) : .swipe(.horizontal, unit: .frontItem))
                .reversed(true)
                .range(0...Double(max(count - 1, 0)))
                .snaps(.every(1))
                .release(.projected(.eased(.milliseconds(400)))))
        // A CARD PULLED UP is the hand's alone - each face says its own drag:
        // let go far enough, it flies out of the deck and leaves it; short
        // of that, it goes back.
        .onItemDismissed { name in try remove(name) }
        // THE TURN'S OWN MOTION, `@State(motion:)`, DRIVES MOVING BETWEEN CARDS;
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

                    Image(.platform(card.icon))
                        .width(disc * 0.55)
                        .height(disc * 0.55)
                        .horizontalAlignment(.center)
                        .verticalAlignment(.center)
                }
                .width(disc)
                .height(disc)
                .horizontalAlignment(.center)

                Text(card.name)
                    .fontSize(large ? 21 : 18)
                    .fontWeight(.bold)
                    .textColor(Palette.onBrand)
                    .horizontalAlignment(.center)
            }
            .spacing(10)
            .verticalAlignment(.center)
        }
        // THE HAND TAKES THE CARD ITSELF where its first move goes up or down;
        // a first move sideways turns the deck. Thrown 120 points up, the
        // card is dismissed: the deck is told, and removes it.
        .interaction(.drag(.vertical, begins: .directional).dismissal(directions: .up, threshold: 120))
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Add, insert, remove, reverse or spread the cards while the deck stands - or while it "
                + "still turns. Nothing here animates a card: after a change of the layout's description "
                + "each card goes from where it was shown to where the new arithmetic puts it on the "
                + "spring `.layoutBodies` names, while the turn's own motion - its `@State(motion:)` - moves the "
                + "parameters, the turn between cards.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Slow turn changes the turn's motion alone: swipe or remove the front card and the turn "
                + "takes longer, while a card added or the order reversed moves as before. Bouncy cards "
                + "changes `.layoutBodies` alone: the cards overshoot their new places, and the turn is as it was.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("In the pile, swipe the front card either way - one card a swipe: it goes out under "
                + "your finger and under the next. The arithmetic is handed `segmentStart`, the card the "
                + "swipe set out from, and the way it goes is the parameters' side of it. Pull a card up "
                + "and let go to send it out of the deck.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
