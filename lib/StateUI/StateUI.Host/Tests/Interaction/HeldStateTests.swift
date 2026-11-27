// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A view the hand holds by its own drag is in its Dragging state: told once as the drag takes it and once as it
// is let go - lifted, taken away, thrown, its drag gone - and never for the hand's moves between; a view that comes
// to hear it mid-drag is told it is held.

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class HeldStateTests: XCTestCase {
    private let bench = LayoutBench()

    /// What the card heard, and whether it still takes a drag.
    private final class Card {
        var heard: [String] = []
        var held: [Bool] = []
        var draggable = true
        var declares = true
        var hearsHeld = false
        var keepsNormal = false
        var enabled = true
    }

    /// A card 100 by 40, larger while the hand holds it, its drag as `drag` says while `card` takes one.
    private func page(_ card: Card, _ drag: Interaction) -> () -> Node {
        {
            VStack {
                let shown = Rectangle().width(100).height(40).interaction(card.draggable ? drag : nil)
                    .isEnabled(card.enabled)
                let heard = card.hearsHeld ? shown.onEvent(ViewContract.heldChanged) { card.held.append($0) } : shown
                let normal = card.keepsNormal ? heard.controlState(.normal) : heard
                (card.declares ? normal.controlState(.dragging) { $0.scale(1.18) } : normal)
                    .motionLaw(.none)
                    .onControlStateChanged { card.heard.append($0.name) }
            }.node
        }
    }

    /// The hand at `phase` on `element`, and a frame after it.
    private func hand(
        _ phase: GesturePhase, moved: Point = .zero, velocity: Point? = nil, point: Point? = nil,
        on element: MountedElement
    ) {
        bench.cycle(on: element) { runtime, element in
            _ = element.hear(.hand(phase, moved: moved, velocity: velocity, point: point), in: runtime)
        }
    }

    private func taken(_ view: MountedElement) {
        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 0, y: 30), on: view)
    }

    /// LIFTED: Dragging as the drag takes the card, larger while held, nothing told for the moves, Normal let go.
    func testACardLiftedIsDraggingWhileHeldAndNormalLetGo() throws {
        let card = Card()
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        XCTAssertEqual(card.heard, ["Dragging"])
        XCTAssertEqual(view.number(.scale), 1.18, "larger in the hand")
        for _ in 0..<5 { hand(.changed, moved: Point(x: 3, y: 4), on: view) }
        XCTAssertEqual(card.heard, ["Dragging"], "the hand's moves tell nothing")

        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])
        XCTAssertEqual(view.number(.scale) ?? 1, 1, "its own size let go")
    }

    /// TAKEN AWAY: the platform taking the hand ends Dragging once.
    func testACardTakenAwayFromTheHandIsNormalAgain() throws {
        let card = Card()
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        hand(.cancelled, on: view)
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])
    }

    /// THROWN: a card past its dismissal's threshold is Normal as it is let go, though it flies on.
    func testACardThrownIsNormalAsItIsLetGo() throws {
        let card = Card()
        bench.mounted(page(card, .drag(.vertical).dismissal(directions: .up, threshold: 30)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 0, y: -40), on: view)
        hand(.ended, velocity: Point(x: 0, y: -900), on: view)
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])
    }

    /// ITS DRAG GONE WHILE HELD: the card is Normal at once, and its lift tells nothing more.
    func testACardWhoseDragGoesWhileHeldIsNormal() throws {
        let card = Card()
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        card.draggable = false
        bench.render()
        bench.cycle()
        XCTAssertEqual(card.heard, ["Dragging", "Normal"], "no drag, no Dragging")

        hand(.ended, velocity: .zero, on: view)
        bench.cycle()
        XCTAssertEqual(card.heard, ["Dragging", "Normal"], "the lift told nothing more")
    }

    /// ITS DRAG GONE WHILE HELD, THE VIEW IS TOLD IT IS LET GO then, as the drag goes - the lift tells nothing more.
    func testACardWhoseDragGoesWhileHeldIsToldItIsLetGo() throws {
        let card = Card()
        card.hearsHeld = true
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        card.draggable = false
        bench.render()
        bench.cycle()
        XCTAssertEqual(card.held, [true, false], "let go as its drag went")

        hand(.ended, velocity: .zero, on: view)
        bench.cycle()
        XCTAssertEqual(card.held, [true, false], "the lift told nothing more")
    }

    /// DISABLED WHILE HELD: the hand ends at its next step, cancelled - the card is told it is let go and is Normal -
    /// and enabled again under the same hand it is not Dragging again.
    func testACardDisabledWhileHeldIsLetGoAtTheHandsNextStep() throws {
        let card = Card()
        card.hearsHeld = true
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        card.enabled = false
        bench.render()
        bench.cycle()
        hand(.changed, moved: Point(x: 0, y: 40), on: view)
        XCTAssertEqual(card.held, [true, false], "let go at the hand's next step")
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])

        card.enabled = true
        bench.render()
        bench.cycle()
        hand(.changed, moved: Point(x: 0, y: 50), on: view)
        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(card.held, [true, false], "the same hand takes it no more")
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])
        XCTAssertEqual(view.number(.scale) ?? 1, 1, "not Dragging again")
    }

    /// DRAGGING DECLARED WHILE THE HAND HOLDS THE CARD holds at once: the hand took it before anything heard it.
    func testDraggingDeclaredWhileTheHandHoldsTheCardHolds() throws {
        let card = Card()
        card.declares = false
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        card.declares = true
        bench.render()
        bench.cycle()
        XCTAssertEqual(view.number(.scale), 1.18, "larger in the hand as Dragging is declared")
    }

    /// DRAGGING TAKEN AWAY WHILE HELD, THE LIFT UNHEARD, AND DECLARED AGAIN: no hand holds the card, so it is not
    /// Dragging - a fact no declared state follows is forgotten.
    func testDraggingDeclaredAgainAfterAnUnheardLiftDoesNotHold() throws {
        let card = Card()
        card.keepsNormal = true
        bench.mounted(page(card, .drag(.both)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        taken(view)
        XCTAssertEqual(view.number(.scale), 1.18)
        card.declares = false
        bench.render()
        bench.cycle()
        hand(.ended, velocity: .zero, on: view)
        card.declares = true
        bench.render()
        bench.cycle()

        XCTAssertEqual(view.number(.scale) ?? 1, 1, "no hand holds it")
    }

    /// A LONG PRESS: the card is not Dragging while the press stands; it is once the press has stood its time and
    /// the drag takes it.
    func testACardTakenByALongPressIsDraggingOnlyOnceTaken() throws {
        let card = Card()
        bench.mounted(page(card, .drag(.both, begins: .longPress)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        XCTAssertEqual(card.heard, [], "a press is no drag")
        bench.frames(Int(HandReading.longPress / 16) + 2)
        hand(.changed, moved: Point(x: 20, y: 0), on: view)
        XCTAssertEqual(card.heard, ["Dragging"])
        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(card.heard, ["Dragging", "Normal"])
    }
}
