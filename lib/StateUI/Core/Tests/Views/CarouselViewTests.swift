// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The library's own carousel: where a card goes in each of its four layouts,
// how long the run the user swipes is, and what the hand on it does to the
// position.
//
// A CarouselView is a Layout whose placements are the four layouts'
// arithmetic, and whose interaction moves the position under the hand - so
// there is nothing in a host to check it against and everything worth pinning
// is here.

import XCTest

@_spi(Host) @testable import StateUI

/// How many cards were described - a class, so the closure that counts into it
/// is not walked for state.
private final class Built {
    var count = 0
}

@MainActor
final class CarouselViewTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A carousel of numbered cards, each showing its own number.
    private func carousel(_ count: Int) -> CarouselView<Range<Int>, Int> {
        CarouselView(0..<count) { number in
            Text("\(number)")
        }
    }

    /// One frame report: eight numbers, of which these tests use the size.
    private func frame(width: Double, height: Double) -> [MemberValue] {
        [.numbers([0, 0, width, height, 0, 0, 0, 0])]
    }

    /// The first node of a kind, however deep it sits.
    private func find(_ type: NodeType, in patch: HostPatch) -> HostPatch? {
        if patch.type == type { return patch }

        for child in patch.children {
            if let found = find(type, in: child) { return found }
        }

        return nil
    }

    /// Every frame handler in a tree, each told the room as the host tells it.
    private func frames(in patch: HostPatch) -> [Int] {
        var found: [Int] = []

        func walk(_ node: HostPatch) {
            if let id = node.events?[.layoutFrameChanged] { found.append(id) }
            node.children.forEach(walk)
        }

        walk(patch)

        return found
    }

    /// The room the last `laid` laid out in - what `placements` feeds, so a
    /// test that states a room reads the cards that room put there.
    private var room = Rect(x: 0, y: 0, width: 352, height: 400)

    /// Where the cycle's clock stands, so two turns in one test are
    /// two different instants - a cycle asked for the moment it already
    /// answered is a cycle with nothing to do.
    private var turned = 0.0

    /// The program the carousel's layout runs, remembered from the render that
    /// described it: a patch names a program only when its description made
    /// another.
    private var program: HostLayoutProgram?

    /// Renders, tells every reader how big the room is, and renders again -
    /// until no reader stands that has not been told, as the run of cards
    /// stands only once its reader knows its room - which is the state a
    /// carousel is in the moment it is on screen: the last patch, and the whole
    /// carousel described as it then stands.
    private func laid(
        _ renders: Renders,
        _ tree: () -> Node,
        width: Double = 352,
        height: Double = 400
    ) -> (patch: HostPatch, whole: HostPatch) {
        room = Rect(x: 0, y: 0, width: width, height: height)

        let first = renders.render(tree())
        program = board(first).program ?? program

        var told: Set<Int> = []
        var patch = first
        for _ in 0..<3 {
            let untold = frames(in: patch).filter { !told.contains($0) }
            guard !untold.isEmpty else { break }
            for id in untold {
                XCTAssertTrue(renders.fire(id, with: frame(width: width, height: height)))
                told.insert(id)
            }
            patch = renders.render(tree())
            program = board(patch).program ?? program
        }

        // The run told its room as well, as the host tells it: the hand is measured against the cards it draws.
        if let program {
            turned += 16
            _ = HostBoundary.cycle(now: turned, reducesMotion: false)
            program.layOut(width, height)
            turned += 16
            _ = HostBoundary.cycle(now: turned, reducesMotion: false)
        }

        return (patch, renders.renderFromScratch(tree()))
    }

    /// The same, described WHOLE - which the fades need: a second render is a
    /// PATCH, and an opacity the room did not change is not in one.
    private func settled(_ tree: () -> Node) -> HostPatch {
        let renders = Renders()

        _ = laid(renders, tree)

        return renders.renderFromScratch(tree())
    }

    /// Where one card was put, to the nearest thousandth - the arithmetic runs
    /// in radians and fractions, so the numbers do not land on the digit.
    private func assertCard(
        _ patch: HostPatch,
        _ index: Int,
        _ rect: Rect,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case .numbers(let put)? = bounds(patch, index) else {
            return XCTFail("card \(index) was placed nowhere", file: file, line: line)
        }

        for (had, wanted) in zip(put, [rect.x, rect.y, rect.width, rect.height]) {
            XCTAssertEqual(had, wanted, accuracy: 0.001, file: file, line: line)
        }
    }

    /// The layout the cards are placed in.
    private func board(_ patch: HostPatch) -> HostPatch {
        find(.layout, in: patch) ?? patch
    }

    /// The placements the carousel's layout program answers, asked the way the
    /// host asks: the room laid out between two turns of the cycle, and the run
    /// read back. NOT ONE OF THEM IS DESCRIBED, so this is where the numbers a
    /// card is drawn at live.
    private func placements(
        _ patch: HostPatch,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> [Placement] {
        guard let run = board(patch).program ?? program else {
            XCTFail("the carousel's layout runs no program", file: file, line: line)
            return []
        }
        program = run

        // THE FIRST CYCLE OF ALL LATCHES rather than runs, so the room is fed
        // after it: a write swallowed by the latch is a write the program never
        // sees. Two turns and the arithmetic has answered.
        let board = Renderer.shared.board

        _ = board.cycle(now: turned, reducesMotion: false)

        run.layOut(room.width, room.height)

        turned += 16
        _ = board.cycle(now: turned, reducesMotion: false)
        turned += 16

        return run.run?().places ?? []
    }

    /// Where one card was put.
    private func bounds(_ patch: HostPatch, _ index: Int) -> MemberValue? {
        let run = placements(patch)

        guard index < run.count else { return nil }

        let box = run[index].bounds

        return .numbers([box.x, box.y, box.width, box.height])
    }

    /// How big one card is DRAWN, against the size it was told - the room's
    /// own answer and the layout's, multiplied together.
    ///
    /// Read off the HEIGHT: a card turned away wears the turn as its `scaleX`,
    /// so that side carries two things at once and this one carries the size
    /// alone.
    private func scale(
        _ patch: HostPatch,
        _ index: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Double {
        let run = placements(patch, file: file, line: line)

        guard index < run.count else {
            XCTFail("card \(index) was drawn at no size", file: file, line: line)
            return 0
        }

        return run[index].transform.height
    }

    // MARK: - The four layouts

    /// A CHANGE OF POSITION DOES NOT DESCRIBE THE CARDS.
    ///
    /// Where each card GOES is the layout program's, worked out from the
    /// position on the host's own frames, so nothing about a card's picture follows the run
    /// being turned. The carousel does read the position - a watcher compares
    /// the value it was described with - but it reads it in a view of its OWN,
    /// beside the deck rather than above it, which is the whole of why a card
    /// crossed leaves the deck standing.
    ///
    /// THE MESSAGE CANNOT SAY THIS: the differ finds the cards unchanged and
    /// sends nothing either way, so what is counted here is the DESCRIBING.
    /// It is what the round of 2026-09-10 was chasing - a card crossed
    /// re-described the whole deck, the message re-measured the page, and on a
    /// Mac a measure invalidates UIKit's focus, whose walk over the view tree
    /// then holds the thread for ~90 ms. notes/driven-state.md.
    func testAChangeOfPositionDoesNotDescribeTheCards() {
        let renders = Renders()
        let standing = State(0)
        let built = Built()

        func tree() -> Node {
            CarouselView(0..<6) { number in
                built.count += 1
                return Text("\(number)")
            }
            .position(standing.projectedValue)
            .node
        }

        _ = laid(renders, tree)

        let made = built.count
        XCTAssertGreaterThan(made, 0, "no card was described at all")

        Renderer.shared.clearInvalidation()
        standing.wrappedValue = 1

        // THE CLEAN WALK, which is what a write that names itself gets: only
        // the elements whose reads intersect the change are built again. A
        // whole-tree render describes everything by construction and could
        // never tell this apart.
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(built.count, made, """
            The cards were described again for a position none of them shows.
            """)
    }

    /// THE CARDS STAND IN READING ORDER, as a stack's views do: the carousel's
    /// layout mirrors right to left.
    func testTheCardsStandInReadingOrder() throws {
        let patch = Renders().render(carousel(3).node)

        XCTAssertEqual(try XCTUnwrap(patch.first(.layout)).properties[.mirrorsRightToLeft], .bool(true))
    }

    /// The card the run is ON stands in the middle of the room, at the size it
    /// was told, and its neighbors stand out from it.
    func testTheChosenCardStandsInTheMiddle() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).node }).patch

        // 352 wide is room for exactly one card at half of it: 176 by 248 in
        // the middle.
        assertCard(showing, 0, Rect(x: 88, y: 76, width: 176, height: 248))

        // And the next one stands just over half a card out.
        assertCard(showing, 1, Rect(x: 179.52, y: 76, width: 176, height: 248))
    }

    /// A ROW puts them side by side, and no wider than the room however many
    /// there are.
    func testARowPutsTheCardsSideBySide() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).layout(.row).node }).patch

        assertCard(showing, 0, Rect(x: 88, y: 76, width: 176, height: 248))
        assertCard(showing, 1, Rect(x: 200.64, y: 76, width: 176, height: 248))
    }

    /// A FAN leans them out and sinks them, so the neighbor sits LOWER as
    /// well as to the side.
    func testAFanLeansTheCardsOutAndSinksThem() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).layout(.fan).node }).patch

        assertCard(showing, 0, Rect(x: 88, y: 76, width: 176, height: 248))
        assertCard(showing, 1, Rect(x: 158.4, y: 92.12, width: 176, height: 248))
    }

    /// A DECK stands the cards one behind another: the card in front whole and
    /// straight in the middle, the next a few points out to the side and down,
    /// smaller and turned a little.
    func testADeckStandsTheCardsOneBehindAnother() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).layout(.deck).node }).patch

        assertCard(showing, 0, Rect(x: 88, y: 76, width: 176, height: 248))
        assertCard(showing, 1, Rect(x: 102, y: 79, width: 176, height: 248))
    }

    /// A SMALL ROOM shows the same carousel smaller rather than a slice of a
    /// large one: the card is at most half the width and within the height.
    ///
    /// SMALLER IS A SCALE, never a smaller rectangle - which is what takes a
    /// card's own content down with it rather than leaving a caption its own
    /// size in a card too narrow to hold it.
    func testASmallRoomShowsTheSameGallerySmaller() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).node }, width: 264, height: 400).patch

        // The rectangle is the size the card was told, in the middle of the
        // room: 176 by 248 about (132, 200).
        assertCard(showing, 0, Rect(x: 44, y: 76, width: 176, height: 248))

        // And 264 * 0.5 / 176 is three quarters of a card, under the middle
        // card's own 1.1.
        XCTAssertEqual(scale(showing, 0), 1.1 * 0.75, accuracy: 0.001)
    }

    /// A CARD STANDS AT ITS STATED SIZE before the run places it. A card the
    /// run has not placed yet is laid out as it is - and one with no size of
    /// its own would fill the whole room, its pictures drawn that large.
    func testACardStandsAtItsStatedSizeBeforeTheRunPlacesIt() {
        // Each card in the wrapper the run places, the card's own inside it.
        let cards = board(Renders().render(carousel(3).node)).children.compactMap(\.children.first)

        XCTAssertEqual(cards.count, 3)
        for card in cards {
            XCTAssertEqual(card.properties["VisualElement.width"], .number(176))
            XCTAssertEqual(card.properties["VisualElement.height"], .number(248))
        }
    }

    /// A ROOM NOT YET MEASURED PLACES NO CARD: until the platform says how big
    /// the room is, every card stands as it is, never drawn at a scale worked
    /// out from nothing.
    func testARoomNotYetMeasuredPlacesNoCard() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).node }, width: 0, height: 0).patch

        XCTAssertEqual(placements(showing).count, 0)
    }

    /// AND A LARGE ROOM SHOWS IT LARGER, up to a point. The size a card is
    /// told is the shape of one and the size it stands at in a room exactly
    /// right for it; a bigger room draws a bigger card, by whichever side has
    /// less to give - and never past the ceiling, beyond which the room is
    /// simply room and the run stands in the middle of it.
    func testALargeRoomShowsTheSameGalleryLarger() {
        let renders = Renders()

        // Room for twice a card, so the ceiling is what answers: 242 by 341,
        // in the middle of a thousand by 575.
        let showing = laid(
            renders, { self.carousel(3).node }, width: 1000, height: 575.36).patch

        assertCard(showing, 0, Rect(x: 412, y: 163.68, width: 176, height: 248))
        XCTAssertEqual(scale(showing, 0), 1.1 * 1.375, accuracy: 0.001)
    }

    /// The card's own size is the author's, and everything scales from it.
    func testTheCardsSizeIsTheAuthors() {
        let renders = Renders()
        let showing = laid(
            renders,
            { self.carousel(3).itemSize(width: 100, height: 100).node }).patch

        // Half of 352 is 176, which is 1.76 cards, and 400 within 116 is 3.45
        // - so the ceiling answers, and a 100-square card is drawn at 137.5.
        assertCard(showing, 0, Rect(x: 126, y: 150, width: 100, height: 100))
        XCTAssertEqual(scale(showing, 0), 1.1 * 1.375, accuracy: 0.001)
    }

    // MARK: - What the user swipes

    /// A carousel told to darken puts most of what a far card wears into the
    /// SHADE and keeps the card nearly opaque - which is the whole point, a
    /// faded card on a wheel showing the card behind it rather than the page.
    func testAShadedGalleryDarkensWhereItWouldHaveFaded() {
        let plain = settled { self.carousel(5).node }

        guard let without = placements(plain).card(4)?.opacity else {
            return XCTFail("a far card said nothing about how opaque it is")
        }

        let shaded = settled {
            self.carousel(5)
                .shade {
                    Rectangle()
                        .fill(Color(hex: 0x000000))
                        .cornerRadius(16)
                }
                .node
        }

        guard let with = placements(shaded).card(4)?.opacity else {
            return XCTFail("a far card of a shaded run said nothing")
        }

        XCTAssertLessThan(without, 0.7, "a plain run sends its far cards away by fading")
        XCTAssertGreaterThan(with, without, """
            told to darken, the same card stays far more opaque - the fade \
            drops to a quarter and the shade carries the rest
            """)

        // AND THE SHADE IS A VIEW, wearing the rest of it: the placed node is a
        // grid of two, and the second is what darkens. HOW dark is the
        // placement's, which is why the wrapper says nothing about it.
        let wrapper = board(shaded).children[4]

        XCTAssertEqual(wrapper.type, .grid)
        XCTAssertEqual(wrapper.children.count, 2)
        XCTAssertNil(wrapper.children[1].properties[.opacity], "the shade's own fade is the number's")

        guard let dark = placements(shaded).card(4)?.shade else {
            return XCTFail("the shade said nothing about how dark it is")
        }

        XCTAssertGreaterThan(dark, 0, "a far card wears a shade")
    }

    /// Both strengths are the author's, and nought turns each one off - so a
    /// carousel can darken without fading at all, which is what a run on a dark
    /// page wants.
    func testEachStrengthIsTheAuthorsToTurnDown() {
        func farCard(_ build: (CarouselView<Range<Int>, Int>) -> CarouselView<Range<Int>, Int>)
            -> (opacity: Double, shade: Double) {
            let card = board(settled { build(self.carousel(5)).node }).children[4]

            guard case .number(let opacity)? = card.properties[.opacity] else { return (1, 0) }

            guard card.children.count > 1,
                  case .number(let shade)? = card.children[1].properties[.opacity]
            else {
                return (opacity, 0)
            }

            return (opacity, shade)
        }

        let mask = Rectangle()
            .fill(Color(hex: 0x000000))
            .cornerRadius(16)

        let whole = farCard { $0.shade { mask } }
        let half = farCard { $0.shade(amount: 0.5) { mask } }
        let none = farCard { $0.shade { mask }.fade(0) }

        XCTAssertEqual(half.shade, whole.shade / 2, accuracy: 0.001, """
            the amount says how far the shade goes, and half of it is half as \
            dark
            """)

        XCTAssertEqual(none.opacity, 1, accuracy: 0.001, """
            a carousel told to fade by nought leaves its far cards as opaque as \
            the one in front, whatever else they wear
            """)

        XCTAssertEqual(none.shade, whole.shade, accuracy: 0.001, "and darkens them as before")
    }

    /// A strength outside 0 to 1 is HELD to it rather than refused: a constant
    /// somebody is still tuning is not a reason to take a page down.
    func testAStrengthOutsideTheRangeIsHeldToIt() {
        func shade(of amount: Double) -> Double {
            placements(settled {
                self.carousel(5)
                    .shade(amount: amount) {
                        Rectangle()
                            .fill(Color(hex: 0x000000))
                    }
                    .node
            }).card(4)?.shade ?? -1
        }

        XCTAssertEqual(shade(of: 4), shade(of: 1), accuracy: 0.001, "above is the whole of it")
        XCTAssertEqual(shade(of: -2), 0, accuracy: 0.001, "and below is none of it")
    }

    /// A SHAPE CHANGED KEEPS THE RUN WHERE IT STANDS: a carousel at its fourth card stands there in its new shape -
    /// the position not written and no handler of it run, no card made anew.
    func testAChangedShapeKeepsTheRunWhereItStands() throws {
        let renders = Renders()
        let shape = State(wrappedValue: CarouselLayout.wheel)
        let position = State(wrappedValue: 3)
        var writes = 0
        position.storage.keep = { _ in writes += 1 }
        var heard: [Int] = []
        func tree() -> Node {
            carousel(6).layout(shape.wrappedValue).position(position.projectedValue)
                .onPositionChanged { heard.append($0) }.node
        }
        let wheel = placements(laid(renders, tree).patch)

        Renderer.shared.clearInvalidation()
        shape.wrappedValue = .fan
        let again = renders.settled(tree(), changed: Renderer.shared.pendingChanges)
        let fan = placements(again)
        XCTAssertNotNil(wheel.card(4))
        XCTAssertNotEqual(wheel.card(4)?.bounds, fan.card(4)?.bounds, "the cards stand in the new shape")
        XCTAssertEqual(position.wrappedValue, 3, "the run stands at the fourth card")
        XCTAssertEqual(writes, 0, "the position not written")
        XCTAssertEqual(heard, [], "nor heard")
        XCTAssertTrue(again.subtree.allSatisfy { !$0.fresh }, "no card made anew")
    }

    /// EACH CARD IS THE BODY ITS GALLERY GIVES ITS ITEMS: with one given, every card is answered it - following its
    /// place - and with none, a body that follows no moving place.
    func testEachCardIsTheBodyItsGalleryGivesItsItems() throws {
        func bodies(_ body: LayoutBody?) throws -> [LayoutBody?] {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            let renders = Renders()
            func tree() -> Node { (body.map { carousel(5).layoutBodies($0) } ?? carousel(5)).node }
            _ = laid(renders, tree)
            return try XCTUnwrap(program).answered().children.map(\.body)
        }
        let plain = try bodies(nil)
        let following = try bodies(.followsLayout(response: .milliseconds(300), damping: 0.8))

        XCTAssertFalse(plain.isEmpty)
        XCTAssertTrue(plain.allSatisfy { $0 == nil }, "none of its own: the carousel's layout decides")
        XCTAssertTrue(
            following.allSatisfy { $0 == .followsLayout(response: .milliseconds(300), damping: 0.8) },
            "behind its place as the hand carries it")
    }

    /// THE GALLERY'S OWN BODY IS NOT ITS CARDS': `layoutBody` is how the carousel comes onto its place in the layout
    /// holding it, `layoutBodies` how each card comes onto its place in the carousel - neither stands for the other.
    func testTheGallerysOwnBodyIsNotItsCards() throws {
        let own = LayoutBody.onChange(response: .milliseconds(160))
        let cards = LayoutBody.followsLayout(response: .milliseconds(300), damping: 0.8)
        func said(_ tree: @escaping () -> Node) throws -> (carousel: LayoutBody?, cards: [LayoutBody?]) {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            _ = laid(Renders(), tree)
            return (
                tree().properties[ViewContract.layoutBody.token].flatMap(LayoutBody.init(memberValue:)),
                try XCTUnwrap(program).answered().children.map(\.body))
        }
        let ownAlone = try said { self.carousel(5).layoutBody(own).node }
        let cardsAlone = try said { self.carousel(5).layoutBodies(cards).node }
        let both = try said { self.carousel(5).layoutBodies(cards).layoutBody(own).node }

        XCTAssertEqual(ownAlone.carousel, own, "the carousel's own, for the layout holding it")
        XCTAssertFalse(ownAlone.cards.isEmpty)
        XCTAssertTrue(ownAlone.cards.allSatisfy { $0 == nil }, "and none of its cards'")
        XCTAssertNil(cardsAlone.carousel, "the cards' body is not the carousel's")
        XCTAssertTrue(cardsAlone.cards.allSatisfy { $0 == cards })
        XCTAssertEqual(both.carousel, own)
        XCTAssertTrue(both.cards.allSatisfy { $0 == cards }, "each said where it was said")
    }

    /// A CARD SAYING ITS OWN BODY IS THAT BODY, over the one its carousel gives every card, as a layout's child is -
    /// and with the carousel giving none.
    func testACardsOwnBodyWinsOverItsGallerys() throws {
        let own = LayoutBody.none
        let cards = LayoutBody.followsLayout(response: .milliseconds(300), damping: 0.8)
        func answered(_ bodies: LayoutBody?) throws -> [LayoutBody?] {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            func tree() -> Node {
                let carousel = CarouselView(0..<3) { number in
                    if number == 0 { Text("\(number)").layoutBody(own) } else { Text("\(number)") }
                }
                return (bodies.map { carousel.layoutBodies($0) } ?? carousel).node
            }
            _ = laid(Renders(), tree)
            return try XCTUnwrap(program).answered().children.map(\.body)
        }

        XCTAssertEqual(try answered(cards), [own, cards, cards])
        XCTAssertEqual(try answered(nil), [own, nil, nil], "a card's own, where its carousel gives none")
    }

    /// A RUN SENT TO A CARD NAMES NONE ON THE WAY: the position written, the
    /// run travels there, and every card it passes is behind or ahead of the
    /// one it goes to - naming it would turn the position back and forth.
    func testARunSentToACardNamesNoneOnTheWay() async throws {
        let renders = Renders()
        let shown = State(1)
        var heard: [Int] = []
        func tree() -> Node {
            carousel(5).position(shown.projectedValue).onPositionChanged { heard.append($0) }.node
        }
        let showing = laid(renders, tree)
        let board = Renderer.shared.board

        shown.wrappedValue = 3
        _ = renders.render(tree())
        _ = await settle()

        // The host animates the phase from card 1 towards card 3: a frame of the way.
        let phase = try XCTUnwrap(find(.layout, in: showing.whole)?.driven?[.parameters]?.state)
        moved(phase, to: 1.4)
        turned += 16
        _ = board.cycle(now: turned, reducesMotion: false)

        XCTAssertEqual(shown.wrappedValue, 3, "the card it goes to, not the one it passes")
        XCTAssertEqual(heard, [3], "the author hears the position once")
    }

    /// A tap ACTIVATES THE CARD IN FRONT, on the card itself, rather than
    /// anywhere along the run: a card behind it hears the tap and does nothing,
    /// and the card in front is handed over by its identity.
    func testATapActivatesTheCardInFront() async throws {
        var heard: [Int] = []
        let renders = Renders()
        let shown = laid(renders, { self.carousel(5).onItemActivated { heard.append($0) }.node })
        let cards = try XCTUnwrap(find(.layout, in: shown.whole)).children.compactMap { $0.events?[.tapped] }

        XCTAssertEqual(cards.count, 5, "every card hears a tap")

        XCTAssertTrue(renders.fire(cards[1]))
        XCTAssertTrue(renders.fire(cards[0]))
        for _ in 0..<100 {
            guard heard.isEmpty else { break }
            stateUIRunJobs()
            try? await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertEqual(heard, [0], "the card in front alone")
    }

    /// A CARD IS OPENED ONCE BY A DOUBLE-CLICK: every card takes a tap a run, and a card opening nothing takes every
    /// tap as it comes.
    func testEveryCardTakesATapARun() throws {
        let renders = Renders()
        let opening = laid(renders, { self.carousel(5).onItemActivated { _ in }.node })
        let cards = try XCTUnwrap(find(.layout, in: opening.whole)).children

        XCTAssertEqual(cards.map { $0.properties[ViewContract.takesOneTapPerRun.token] }, Array(repeating: true.memberValue, count: 5))

        let still = laid(Renders(), { self.carousel(5).node })
        let stillCards = try XCTUnwrap(find(.layout, in: still.whole)).children
        XCTAssertEqual(stillCards.compactMap { $0.properties[ViewContract.takesOneTapPerRun.token] }, [])
    }

    /// EVERY HANDLER OF A GALLERY'S EVENT RUNS, in the order written: the card in front opened, and the position.
    func testEveryHandlerOfAGallerysEventRunsInWritingOrder() async throws {
        var heard: [String] = []
        let renders = Renders()
        let position = State(0)
        func tree() -> Node {
            carousel(5).position(position.projectedValue)
                .onItemActivated { heard.append("opened \($0) first") }
                .onItemActivated(policy: .runConcurrently) { heard.append("opened \($0) second") }
                .onPositionChanged { heard.append("at \($0) first") }
                .onPositionChanged(policy: .runConcurrently) { heard.append("at \($0) second") }
                .node
        }
        let shown = laid(renders, tree)
        let cards = try XCTUnwrap(find(.layout, in: shown.whole)).children.compactMap { $0.events?[.tapped] }

        XCTAssertTrue(renders.fire(cards[0]))
        for _ in 0..<100 {
            guard heard.count < 2 else { break }
            stateUIRunJobs()
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTAssertEqual(heard, ["opened 0 first", "opened 0 second"])

        position.wrappedValue = 2
        _ = renders.render(tree())
        _ = await settle()
        XCTAssertEqual(heard.suffix(2), ["at 2 first", "at 2 second"])
    }

    /// EACH HANDLER OF THE POSITION GOES THROUGH A GATE OF ITS OWN: one held under `.ignoreWhileRunning` keeps no
    /// other from running.
    func testEachHandlerOfThePositionHasAGateOfItsOwn() async {
        let renders = Renders()
        let position = State(0)
        var heard: [Int] = []
        func tree() -> Node {
            CarouselView(0..<3) { Text("\($0)") }
                .position(position.projectedValue)
                .onPositionChanged(policy: .ignoreWhileRunning) { _ in
                    heard.append(1)
                    try await Task.sleep(for: .seconds(60))
                }
                .onPositionChanged(policy: .ignoreWhileRunning) { _ in heard.append(2) }
                .node
        }
        _ = renders.render(tree())
        position.wrappedValue = 1
        _ = renders.render(tree())
        _ = await settle()

        XCTAssertEqual(heard, [1, 2])
        _ = renders.render(VStack {}.node)
        _ = await settle()
    }

    /// A HANDLER OF THE POSITION NO LONGER WRITTEN ENDS ITS RUN as the carousel is built without it, with no other
    /// position coming, as an element's handler does.
    func testAHandlerOfThePositionNoLongerWrittenEndsItsRun() async {
        let renders = Renders()
        let (position, hears) = (State(0), State(true))
        let gate = Gate(.ignoreWhileRunning)
        func tree() -> Node {
            let carousel = CarouselView(0..<3) { Text("\($0)") }.position(position.projectedValue)
            return (hears.wrappedValue
                ? carousel.onPositionChanged(gate: gate) { _ in try await Task.sleep(for: .seconds(60)) }
                : carousel).node
        }
        _ = renders.render(tree())
        position.wrappedValue = 1
        _ = renders.render(tree())
        _ = await settle()
        XCTAssertTrue(gate.isBusy, "the handler runs")

        hears.wrappedValue = false
        _ = renders.render(tree())
        await gate.waitWhileBusy()
        XCTAssertFalse(gate.isBusy, "its run ended with it")

        _ = renders.render(VStack {}.node)
        await gate.endEveryRun()
    }

    /// A carousel the user may not swipe still answers a tap on the card in front: nothing scrolls, so the
    /// target stands where the card does.
    func testAGalleryNobodyMaySwipeAnswersATapOnItsCardInFront() throws {
        let renders = Renders()
        let shown = laid(renders, { self.carousel(5).isSwipeEnabled(false).onItemActivated { _ in }.node })

        XCTAssertNotNil(tappable(in: shown.whole), "the carousel laid no target")
    }

    /// A carousel nobody asked for a tap lays no target at all.
    func testAGalleryNobodyAskedForATapAnswersNone() throws {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(5).node }).whole

        XCTAssertNil(tappable(in: showing))
    }

    /// THE CARD IN FRONT ANSWERS THE PRESS. The hand on the layout takes a
    /// drag, and the card in front hears the tap - on the face inside its
    /// holder rather than on the holder, whose placement the host rewrites on
    /// its own frames.
    @MainActor
    func testTheCardInFrontIsPressedWhileTheTapIsAnswered() async throws {
        let renders = Renders()
        let view = carousel(5).onItemActivated { _ in }
        let showing = laid(renders, { view.node }).whole

        let target = try XCTUnwrap(tappable(in: showing))
        let tap = try XCTUnwrap(target.events?[.tapped])

        XCTAssertTrue(renders.fire(tap))

        XCTAssertEqual(faces(in: renders.render(view.node)).first, .number(0.96))

        // AND IT LETS GO BY ITSELF. Drained to the end rather than left
        // holding: a handler still part-way through is a job queued on this
        // library's executor, and the next test to count what a drain ran
        // would count this one's.
        var back: MemberValue?
        let deadline = Date().addingTimeInterval(2)

        while Date() < deadline, back == nil {
            stateUIRunJobs()
            try? await Task.sleep(nanoseconds: 5_000_000)
            back = faces(in: renders.render(view.node)).first
        }

        XCTAssertEqual(back, .number(1))
    }

    /// One element of a message, by the identity it was given.
    private func node(_ id: ElementID, in patch: HostPatch) -> HostPatch? {
        if patch.id == id { return patch }

        for child in patch.children {
            if let found = node(id, in: child) { return found }
        }

        return nil
    }

    /// The box a tap is answered on, if the carousel laid one.
    private func tappable(in patch: HostPatch) -> HostPatch? {
        func walk(_ node: HostPatch) -> HostPatch? {
            if node.events?[.tapped] != nil { return node }

            for child in node.children {
                if let found = walk(child) { return found }
            }

            return nil
        }

        return walk(patch)
    }

    /// How big each card's FACE is drawn inside its placement - the press, and
    /// nothing else, since the placement itself is written a level above.
    private func faces(in patch: HostPatch) -> [MemberValue] {
        var found: [MemberValue] = []

        func walk(_ node: HostPatch) {
            if node.type == .text, let scale = node.properties[.scale] { found.append(scale) }

            node.children.forEach(walk)
        }

        walk(patch)

        return found
    }

    /// A carousel nobody may swipe hears no hand: the user's hand is stopped,
    /// and the cards still stand where the run puts them.
    func testAGalleryNobodyMaySwipeHearsNoHand() {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).isSwipeEnabled(false).node }).whole

        XCTAssertEqual(find(.layout, in: showing)?.moved.count, 0)
        XCTAssertNotNil(find(.layout, in: showing))
    }

    /// And one with nothing to show shows what it was given instead.
    func testAnEmptyGalleryShowsWhatItWasGiven() {
        let renders = Renders()
        let patch = renders.render(
            CarouselView([Int]()) { number in Text("\(number)") }
                .emptyView { Text("nothing here") }
                .node)

        XCTAssertNil(find(.zStack, in: patch))
        XCTAssertEqual(find(.text, in: patch)?.properties[.text], .string("nothing here"))
    }

    // MARK: - What the host is told

    /// The cards are placed by a layout PROGRAM: the message names it, no
    /// state carries the run or the room, and one cycle after the host said
    /// the room answers where the cards go.
    func testTheCardsArePlacedByALayoutProgram() throws {
        let renders = Renders()
        let showing = laid(renders, { self.carousel(3).node }).whole
        let placer = board(showing)

        XCTAssertNotNil(program, "the layout runs a program")
        XCTAssertNil(placer.driven?[.area])
        XCTAssertNil(placer.driven?[.layoutFrame])

        let run = placements(showing)

        guard run.count == 3 else {
            return XCTFail("the program placed \(run.count) children of three, one a card")
        }

        XCTAssertEqual(run[0].bounds.x, 88, accuracy: 0.001)
        XCTAssertEqual(run[1].bounds.x, 179.52, accuracy: 0.001)
    }

    /// The shade is a NUMBER to the host, and its ABSENCE is a number too: a
    /// carousel with no shade view answers `unshaded`, which is the one value an
    /// opacity cannot be, and one with a shade answers what the arithmetic
    /// said. Without that the host could not tell a card wearing NONE of a
    /// shade from a run that has no shade at all, both of which say nought.
    func testAGallerySaysWhetherItHasAShadeAtAll() {
        let bare = placements(laid(Renders(), { self.carousel(3).node }).whole)

        XCTAssertEqual(bare.first?.shade, Placement.unshaded, """
            a carousel given no shade view says so on every card, whatever \
            the arithmetic answered
            """)

        let shaded = placements(
            laid(Renders(), {
                self.carousel(3)
                    .shade {
                        Rectangle()
                            .fill(.black)
                    }
                    .node
            }).whole)

        XCTAssertEqual(shaded.first?.shade, 0, "the card in front wears none of it")
        XCTAssertTrue((shaded.card(2)?.shade ?? -1) > 0, "and a card behind it wears some")
    }

    /// A CHANGE OF LAYOUT REACHES THE CARDS - end to end, through the number:
    /// the layout is read in the carousel's body, so another layout is a change
    /// of the description, and the program the render hands the host again
    /// puts the cards where the new layout says.
    func testAChangeOfLayoutReachesTheCards() {
        let renders = Renders()

        _ = laid(renders, { self.carousel(3).node })

        let lined = placements(renders.render(self.carousel(3).layout(.row).node))
        let fanned = placements(renders.render(self.carousel(3).layout(.fan).node))

        // THE CARD BEHIND, never the one in front: the front card stands in
        // the middle of the room whatever layout the run is in, and it is where
        // its NEIGHBORS go that the layouts disagree about.
        guard let row = lined.card(2)?.bounds, let fan = fanned.card(2)?.bounds else {
            return XCTFail("the carousel placed no cards")
        }

        XCTAssertNotEqual(row, fan, "the cards stand where the layout they were last told puts them")
    }
}

private extension Array where Element == Placement {
    /// The placement of one card, or nil where the run placed none.
    func card(_ index: Int) -> Placement? {
        indices.contains(index) ? self[index] : nil
    }
}
