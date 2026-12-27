// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A VALUE THAT CHANGES TRAVELS. What these pin is the Swift half of that: which
// property changes get a motion written beside them, which get none, and what
// the numbers in one are.
//
// The rule is one sentence - every property of a CONTINUING element whose value
// has a half-way - and everything below is one of the ways out of it: an element
// being described for the first time, a value with no half-way, a place or a
// count, a property the library computes, and a READING a control wrote back,
// which arrives because a value following a finger must not lag behind it.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class MotionTests: XCTestCase {
    /// A panel of a stated opacity, which is a number with a half-way.
    private func panel(_ opacity: Double, id: String = "panel") -> Node {
        ZStack { Text("x") }.opacity(opacity).id(id).node
    }

    // ---- What travels -------------------------------------------------------

    /// A law read back from lanes that are no law - not a number, past any whole number, too few - is the plainest
    /// law there is, never a trap.
    func testALawReadFromLanesThatAreNoneStopsNothing() {
        XCTAssertEqual(LawLanes.motion(of: [2, .nan, .nan]), .eased(.milliseconds(0)))
        XCTAssertEqual(LawLanes.motion(of: [3, .infinity, 0.5]), .spring(response: .milliseconds(0), damping: 0.5))
        XCTAssertEqual(LawLanes.motion(of: [2]), MotionLaw.none)
        XCTAssertEqual(LawLanes.motion(of: [2, 300, 4]), .eased(.milliseconds(300), curve: Easing(rawValue: 4) ?? .cubicOut))
    }

    /// A glide lies on the image as its kind and its longest, and reads back as itself.
    func testAGlideTravelsAsItsLongest() {
        let glide = MotionLaw.glide(longest: .milliseconds(640))

        XCTAssertEqual(LawLanes.lanes(of: glide), [5, 640, 0])
        XCTAssertEqual(LawLanes.motion(of: LawLanes.lanes(of: glide)), glide)
    }

    func testAChangedNumberTravelsAtTheApplicationsMotion() {
        let renders = Renders()

        renders.render(panel(1))
        let patch = renders.render(panel(0.25))

        let motion = patch.describedMotions[.opacity]
        XCTAssertEqual(patch.properties[.opacity], .number(0.25), "the target rides as itself")
        XCTAssertEqual(motion?.law, .standard)
    }

    func testTheApplicationSaysHowEverythingTravels() {
        let renders = Renders()
        let own = MotionLaw.spring(response: .milliseconds(260), damping: 0.8)

        renders.render(panel(1), law: own)
        let patch = renders.render(panel(0.25), law: own)

        XCTAssertEqual(patch.describedMotions[.opacity]?.law, own)
    }

    func testAColorTravels() {
        let renders = Renders()

        renders.render(ZStack { Text("x") }.background(Color(hex: 0x000000)).id("b").node)
        let patch = renders.render(
            ZStack { Text("x") }.background(Color(hex: 0xFFFFFF)).id("b").node)

        XCTAssertNotNil(patch.describedMotions[.background])
    }

    func testEdgesTravel() {
        let renders = Renders()

        renders.render(VStack { Text("x") }.padding(Insets(4)).id("s").node)
        let patch = renders.render(VStack { Text("x") }.padding(Insets(16)).id("s").node)

        XCTAssertNotNil(patch.describedMotions[.padding])
    }

    // ---- What arrives instead ----------------------------------------------

    /// The first thing anyone sees is always the thing itself. An element being
    /// described for the first time has no "before" to travel from, so first
    /// render at target is a fact of the bytes rather than a rule the host has
    /// to work out.
    func testAFirstDescriptionCarriesNoMotion() {
        let renders = Renders()

        let patch = renders.render(panel(0.25))

        XCTAssertEqual(patch.properties[.opacity], .number(0.25))
        XCTAssertTrue(patch.describedMotions.isEmpty)
    }

    /// A resync describes the whole tree to a host that may be holding nothing.
    /// There is no "before" on that side either.
    func testAResyncCarriesNoMotion() {
        let renders = Renders()

        renders.render(panel(1))
        let patch = renders.renderFromScratch(panel(0.25))

        XCTAssertEqual(patch.properties[.opacity], .number(0.25))
        XCTAssertTrue(patch.describedMotions.isEmpty)
    }

    /// A control being built again cannot travel from what the last one showed.
    func testAReplacedElementCarriesNoMotion() {
        let renders = Renders()

        renders.render(panel(1))
        let patch = renders.render(Text("x").opacity(0.25).id("panel").node)

        XCTAssertTrue(patch.replace)
        XCTAssertTrue(patch.describedMotions.isEmpty)
    }

    func testAViewToldToStayStillDoesNot() {
        let renders = Renders()

        renders.render(ZStack { Text("x") }.opacity(1).motionLaw(.none).id("p").node)
        let patch = renders.render(ZStack { Text("x") }.opacity(0.25).motionLaw(.none).id("p").node)

        XCTAssertEqual(patch.properties[.opacity], .number(0.25))
        XCTAssertTrue(patch.describedMotions.isEmpty)
    }

    /// One element's motion is that element's. Nothing in this library reaches
    /// down a tree.
    func testAMotionIsNotInherited() {
        let renders = Renders()

        func tree(_ opacity: Double) -> Node {
            VStack {
                ZStack { Text("x") }.opacity(opacity).id("inner")
            }
            .motionLaw(.none)
            .id("outer")
            .node
        }

        renders.render(tree(1))
        let patch = renders.render(tree(0.25))

        XCTAssertNotNil(
            patch.child("inner")?.describedMotions[.opacity],
            "the child travels at the application's motion, not its parent's")
    }

    /// A modifier written ON a composed view is about that view, and a
    /// modifier that compiles, renders nothing and says nothing is the one
    /// failure this library refuses to ship.
    func testAMotionWrittenOnAComposedViewReachesWhatItIsMadeOf() {
        struct Panel: View {
            let fade: Double

            var body: some View {
                ZStack { Text("x") }.opacity(fade)
            }
        }

        let renders = Renders()

        renders.render(Panel(fade: 1).motionLaw(.none).id("p").node)
        let patch = renders.render(Panel(fade: 0.25).motionLaw(.none).id("p").node)

        XCTAssertEqual(patch.properties[.opacity], .number(0.25))
        XCTAssertTrue(patch.describedMotions.isEmpty, "the view was told to stay still")
    }

    /// There is no half of a word.
    func testAValueWithNoHalfWayArrives() {
        let renders = Renders()

        renders.render(Text("one").id("l").node)
        let patch = renders.render(Text("two").id("l").node)

        XCTAssertEqual(patch.properties[.text], .string("two"))
        XCTAssertTrue(patch.describedMotions.isEmpty)
    }

    /// Nothing walks a whole number: which tab, which item, which row.
    func testAPlaceOrACountNeverTravels() {
        let renders = Renders()

        renders.render(Text("x").gridRow(0).id("l").node)
        let patch = renders.render(Text("x").gridRow(3).id("l").node)

        XCTAssertEqual(patch.properties[.gridRow], .number(3))
        XCTAssertTrue(patch.describedMotions.isEmpty)

        // EVERY ONE OF THEM, not just the one above. What this holds is that
        // the DIFFER honors the whole list rather than the one property a
        // test happened to write: taking the check out of the differ fails
        // here naming `maximumLength`, `gridRowSpan` and `zIndex`.
        //
        // WHAT IT CANNOT HOLD is a member that stops saying so, since the
        // members are what it walks. That belongs to whoever changes one, and
        // `ElementProperty.travels` says so where it is declared.
        //
        // A NUMBER is what each is given, because a number is exactly the
        // value that would travel if the property were not on the list.
        // The split's committed sizes go through their typed event in testCommittedSplitSizesNeverTravel.
        for property in LibraryContracts.facts.filter({ !$0.value.travels }).keys.sorted() where property != .adjustments {
            let alone = Renders()
            // On an element wearing it: one that does not leaves it out.
            let wearer = LibraryContracts.elements.first { element in
                element.worn.contains { $0.members.contains { keyName(of: $0) == property.name } }
            }
            let type = wearer?.nodeType ?? TextContract.nodeType
            let node = { (value: Double) in Node(type: type, id: "l", properties: [property: .number(value)]) }

            alone.render(node(0))

            let moved = alone.render(node(3))

            XCTAssertEqual(
                moved.properties[property], .number(3),
                "\(property.name) did not change at all, so this proves nothing")
            XCTAssertTrue(
                moved.describedMotions.isEmpty,
                "\(property.name) traveled, and no member that does not travel may")
        }
    }

    func testCommittedSplitSizesNeverTravel() throws {
        XCTAssertFalse(SplitViewContract.adjustments.travels)
        let renders = Renders()
        let first = renders.render(SplitView(.horizontal) { Text("One").id("one"); Text("Two").id("two") }.node)
        let resized = try XCTUnwrap(first.events?[SplitViewContract.resized.token])
        for weight in [1.25, 1.75] {
            let adjustment = SplitAdjustment(orientation: .horizontal, sizes: [
                SplitElementAdjustment(element: .named("one"), declared: .fill, value: .proportional(weight)),
                SplitElementAdjustment(element: .named("two"), declared: .fill, value: .proportional(2 - weight)),
            ], slackWeight: 0)
            let made = SplitViewAdjustment(panels: [.named("one"), .named("two")], adjustment: adjustment)
            XCTAssertTrue(renders.fire(resized, with: [made.memberValue]))
            let patch = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
            let written = try XCTUnwrap(patch.properties[SplitViewContract.adjustments.token])
            XCTAssertEqual([SplitAdjustment](memberValue: written), [adjustment])
            XCTAssertTrue(patch.describedMotions.isEmpty, "a completed resize updates the structural sizes directly")
        }
    }

    /// WHERE A CHILD SITS IS THE HOST'S, not a property's: a placement arrives
    /// and the LAYOUT carries the child from one place to the next. The values
    /// the author wrote on the same view travel as usual.
    func testAPlacementArrivesWhileTheRestOfTheViewTravels() {
        let renders = Renders()

        func row(_ y: Double, _ opacity: Double) -> Node {
            ZStack { Text("x") }
                .area(.absolute(Rect(x: 0, y: y, width: 1, height: 40)))
                .opacity(opacity)
                .id("row")
                .node
        }

        renders.render(row(0, 1))
        let patch = renders.render(row(80, 0.5))

        XCTAssertNil(patch.describedMotions[.area], "the placement arrives")
        XCTAssertNotNil(patch.describedMotions[.opacity], "what the author wrote travels")
    }

    /// A layout says how its children travel, and one that says nothing
    /// travels the way the application does - which is not in the patch at all.
    func testALayoutSaysHowItsChildrenTravelOnlyWhenItDiffers() {
        let renders = Renders()

        let plain = renders.render(VStack { Text("x") }.id("s").node)
        XCTAssertNil(plain.layoutMotion, "a layout that agrees says nothing")

        let told = renders.render(
            VStack { Text("x") }.motionLaw(.none).id("s").node)

        XCTAssertEqual(told.layoutMotion?.law, MotionLaw.none)

        let back = renders.render(VStack { Text("x") }.id("s").node)

        XCTAssertEqual(
            back.layoutMotion?.law, MotionLaw.inherited,
            "and a layout that STOPS saying so has to be heard saying it")
    }

    /// A view that says nothing of its own says nothing in the patch: it
    /// travels the way the application does, and that is one number said once.
    func testAViewWithNoMotionOfItsOwnSaysNothing() {
        let renders = Renders()

        XCTAssertNil(renders.render(Text("x").id("l").node).layoutMotion)
    }

    /// A view that ANSWERS for itself says so, whatever it is - because what
    /// the host decides follows that answer: where it puts children, what a
    /// control state changes, and whether showing and hiding crosses.
    func testAViewThatAnswersForItselfSaysSo() {
        let renders = Renders()

        XCTAssertEqual(
            renders.render(Text("x").motionLaw(.none).id("l").node).layoutMotion?.law,
            MotionLaw.none)
    }

    /// A CONTROL STATE's values cross as the control's own: under the
    /// application's motion, and at once under `.motionLaw(.none)`.
    func testAControlStatesValuesTravelAsTheControlsOwn() {
        func button(_ enabled: Bool, still: Bool) -> Node {
            let base = Button("Save")
                .isEnabled(enabled)
                .controlState(.disabled) { $0.background(Color(hex: 0xCCCCCC)) }

            return (still ? base.motionLaw(.none) : base).id("b").node
        }

        let traveling = Renders()
        traveling.render(button(true, still: false))
        let entered = traveling.render(button(false, still: false))
        XCTAssertEqual(entered.properties["background"], Color(hex: 0xCCCCCC).memberValue)
        XCTAssertNotNil(entered.describedMotions["background"], "it crosses as the application's values do")

        let still = Renders()
        still.render(button(true, still: true))
        XCTAssertNil(still.render(button(false, still: true)).describedMotions["background"], "and at once under none")
    }

    /// A CONTROL STATE LEFT TAKES ITS VALUES AWAY UNDER THE SAME MOTION: a value
    /// only the state stated - a scale while held down - is taken away with a
    /// motion beside it, for the host to travel it back to its rest; under
    /// `.motionLaw(.none)` it goes at once.
    func testAValueAStateTakesAwayTravelsBack() {
        func button(_ enabled: Bool, still: Bool) -> Node {
            let base = Button("Save")
                .isEnabled(enabled)
                .controlState(.disabled) { $0.scale(0.9) }

            return (still ? base.motionLaw(.none) : base).id("b").node
        }

        let traveling = Renders()
        traveling.render(button(false, still: false))
        let left = traveling.render(button(true, still: false))
        XCTAssertEqual(left.clearedProperties, [.scale], "the state's scale taken away")
        XCTAssertEqual(left.describedMotions[.scale]?.law, .standard, "under the control's motion")

        let still = Renders()
        still.render(button(false, still: true))
        XCTAssertNil(still.render(button(true, still: true)).describedMotions[.scale], "and at once under none")
    }

    // ---- Which values a motion is about --------------------------------------

    /// A motion may name WHICH values it is about, and the rest keep whatever
    /// they had. What a panel whose content changes shape wants: it crosses to
    /// its new place and takes its new size at once.
    func testAMotionMayNameWhichValuesItIsAbout() {
        let renders = Renders()

        func panel(_ width: Double, _ color: Color) -> Node {
            ZStack { Text("x") }
                .width(width)
                .background(color)
                .motionLaw(.none, .size)
                .id("p")
                .node
        }

        renders.render(panel(100, Color(hex: 0x000000)))
        let patch = renders.render(panel(300, Color(hex: 0xFFFFFF)))

        XCTAssertEqual(patch.properties["VisualElement.width"], .number(300))
        XCTAssertNil(patch.describedMotions["VisualElement.width"], "the size arrives")
        XCTAssertNotNil(patch.describedMotions[.background], "the color still travels")
    }

    func testPathCoordinatesMoveWithShapeAndIgnoreColorLaws() {
        func moves(holding still: MotionValues) -> Bool {
            let renders = Renders()
            func view(_ x: Double) -> Node {
                Path(PathGeometry(from: .zero) { $0.line(to: Point(x: x, y: 20)) })
                    .motionLaw(.none, still).id("path").node
            }
            renders.render(view(10))
            return renders.render(view(20)).describedMotions[PathContract.geometry.token] != nil
        }
        XCTAssertTrue(moves(holding: .color))
        XCTAssertFalse(moves(holding: .shape))
    }

    /// A shape's corners and outline are its shape, not its size: a size held
    /// still leaves them traveling, and a law naming the shape holds them.
    func testAShapesCornersAndOutlineAreItsShapeNotItsSize() {
        func panel(_ wide: Bool, still: MotionValues) -> Node {
            Rectangle()
                .width(wide ? 300 : 120)
                .cornerRadius(wide ? 28 : 8)
                .lineWidth(wide ? 4 : 1)
                .motionLaw(.none, still)
                .id("p")
                .node
        }

        let sizeStill = Renders()
        sizeStill.render(panel(false, still: .size))
        let resized = sizeStill.render(panel(true, still: .size))
        XCTAssertNil(resized.describedMotions["VisualElement.width"], "the size arrives")
        XCTAssertNotNil(resized.describedMotions[.cornerRadius], "the corners travel")
        XCTAssertNotNil(resized.describedMotions["Shape.lineWidth"], "the outline travels")

        let shapeStill = Renders()
        shapeStill.render(panel(false, still: .shape))
        let reshaped = shapeStill.render(panel(true, still: .shape))
        XCTAssertNotNil(reshaped.describedMotions["VisualElement.width"], "the size travels")
        XCTAssertNil(reshaped.describedMotions[.cornerRadius], "the corners arrive")
        XCTAssertNil(reshaped.describedMotions["Shape.lineWidth"], "the outline arrives")
    }

    /// And a law naming values may say a motion rather than none.
    func testALawNamingValuesMaySayAMotionRatherThanNone() {
        let renders = Renders()
        let own = MotionLaw.spring(response: .milliseconds(240))

        func panel(_ fade: Double, _ width: Double) -> Node {
            ZStack { Text("x") }
                .opacity(fade)
                .width(width)
                .motionLaw(own, .opacity)
                .id("p")
                .node
        }

        renders.render(panel(1, 100))
        let patch = renders.render(panel(0.2, 300))

        XCTAssertEqual(patch.describedMotions[.opacity]?.law, own)
        XCTAssertEqual(patch.describedMotions["VisualElement.width"]?.law, .standard,
                       "what no law names travels the way everything else does")
    }

    /// The LAST law that names a value is the one that answers for it, which
    /// is what a modifier written later means everywhere else here.
    func testTheLastLawThatNamesAValueAnswersForIt() {
        let renders = Renders()

        func panel(_ width: Double) -> Node {
            ZStack { Text("x") }
                .width(width)
                .motionLaw(.none, .size)
                .motionLaw(.eased(.milliseconds(500)), .width)
                .id("p")
                .node
        }

        renders.render(panel(100))
        let patch = renders.render(panel(300))

        XCTAssertEqual(patch.describedMotions["VisualElement.width"]?.law, .eased(.milliseconds(500)))
    }

    /// A LAYOUT says which parts of a child's place travel, since a place is
    /// not a property and cannot carry a motion beside it.
    func testALayoutSaysWhichPartsOfAPlaceTravel() {
        let renders = Renders()

        let patch = renders.render(
            VStack { Text("x") }.motionLaw(.none, .size).id("s").node)

        XCTAssertEqual(patch.lanes, .place, "the corner travels; the sides arrive")
    }

    // ---- A frame read changes nothing ----------------------------------------

    /// WHAT READS A FRAME DECIDES NOTHING ABOUT MOTION: a size in a layout whose frame is read - by a handler or a
    /// key, at either stage, on the layout, on the view itself or on a view beside it - travels as the same
    /// change does where nothing is read.
    func testAFrameReadChangesNoMotion() {
        let fed = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
        let rooms: [(String, (Double) -> Node)] = [
            ("nothing read", { width in
                VStack { ZStack { Text("x") }.width(width).id("held") }.id("room").node
            }),
            ("the layout's frame heard", { width in
                VStack { ZStack { Text("x") }.width(width).id("held") }.samples(\.layoutFrame) { _ in }.id("room").node
            }),
            ("the layout's frame read by key", { width in
                VStack { ZStack { Text("x") }.width(width).id("held") }
                    .samples(\.layoutFrame, into: fed.projectedValue).id("room").node
            }),
            ("the view's own frame heard", { width in
                VStack { ZStack { Text("x") }.width(width).samples(\.layoutFrame) { _ in }.id("held") }.id("room").node
            }),
            ("the view's own drawn frame heard", { width in
                VStack { ZStack { Text("x") }.width(width).samples(\.presentationFrame) { _ in }.id("held") }
                    .id("room").node
            }),
            ("a view beside it heard", { width in
                VStack {
                    Text("measured").samples(\.layoutFrame) { _ in }
                    ZStack { Text("x") }.width(width).id("held")
                }
                .id("room").node
            }),
        ]

        for (name, room) in rooms {
            let renders = Renders()
            let first = renders.render(room(100))
            let patch = renders.render(room(300))

            XCTAssertEqual(patch.child("held")?.properties["VisualElement.width"], .number(300), name)
            XCTAssertEqual(patch.child("held")?.describedMotions["VisualElement.width"]?.law, .standard, name)
            XCTAssertEqual(first.lanes, .all, "\(name): every part of a child's place travels")
        }
    }

    /// A gradient is the same picture in different colors, so it crosses -
    /// which is what keeps a theme change uniform.
    func testAGradientTravels() {
        let renders = Renders()

        func panel(_ from: Color) -> Node {
            VStack { Text("x") }
                .background(.linearGradient([
                    GradientStop(from, 0),
                    GradientStop(Color(hex: 0xFFFFFF), 1),
                ]))
                .id("p")
                .node
        }

        renders.render(panel(Color(hex: 0x000000)))
        let patch = renders.render(panel(Color(hex: 0xFF0000)))

        XCTAssertNotNil(patch.describedMotions[.background])
    }

    // ---- A write of its own -------------------------------------------------

    /// A DRAG LANDS, AND AN ASSIGNMENT TRAVELS - the rule a two-way input
    /// keeps now that the host carries what it borrows.
    ///
    /// A drag is the HOST's write onto the channel's value and destination
    /// together, so nothing is left to travel and the state reads the thumb
    /// where the finger put it. An author's own write to the same state moves
    /// the destination alone, and the host animates the thumb there under the
    /// element's law - which is the one difference between a report and an
    /// assignment, and it is a fact of the lanes rather than of a mark.
    func testADraggedSliderWritesItsReportBackWithoutTraveling() {
        let volume = State(wrappedValue: 0.5)
        let renders = Renders()

        renders.render(Slider(volume.projectedValue).id("s").node)

        let board = Renderer.shared.board
        board.cycle(now: 0, reducesMotion: false)
        _ = board.dirty()

        dragged(volume.number, to: 0.7)
        board.cycle(now: 16, reducesMotion: false)

        XCTAssertEqual(volume.wrappedValue, 0.7, "the report was written back")
        XCTAssertTrue(board.dirty().isEmpty, "and nothing was left to travel")

        volume.wrappedValue = 1
        board.cycle(now: 32, reducesMotion: false)

        let sent = board.dirty().first { $0.number == volume.number }

        XCTAssertNotNil(sent, "an assignment crosses")
        XCTAssertNotEqual(sent.map { $0.mask & ChannelLanes<Double>.mask(of: .destination) }, 0,
                          "as a destination, for the host to animate the thumb to")
        XCTAssertEqual(sent.map { $0.mask & ChannelLanes<Double>.mask(of: .value) }, 0,
                       "and not as a value put there at once")
    }

    /// A `Stepper` is the other control the host animates for a plain `Double`,
    /// and it answers the same way - so the guard covers both of them rather
    /// than the one that happened to be written first.
    func testASteppedValueIsWrittenBackWithoutTraveling() {
        let servings = State(wrappedValue: 2.0)
        let renders = Renders()

        renders.render(Stepper(servings.projectedValue).id("s").node)

        let board = Renderer.shared.board
        board.cycle(now: 0, reducesMotion: false)
        _ = board.dirty()

        dragged(servings.number, to: 3)
        board.cycle(now: 16, reducesMotion: false)

        XCTAssertEqual(servings.wrappedValue, 3, "the report was written back")
        XCTAssertTrue(board.dirty().isEmpty, "and nothing was left to travel")
    }

    // ---- One transform, about the view's own center -------------------------

    /// ONE TRANSFORM, HAPPENING IN THE ORDER IT IS WRITTEN. Each part is done
    /// to what the parts before it made - so a move written BEFORE a turn is
    /// swung round by it, and one written after is not - and all of the
    /// arithmetic is StateUI's, so the chain is the same numbers and the
    /// same picture on every platform. What comes out is five plain
    /// properties: a rotation, two translations and two scales.
    func testATransformHappensInTheOrderItIsWritten() throws {
        let renders = Renders()

        func tree(_ built: ViewTransform) -> Node {
            stack([Text("x").transform(built).id("one").node], id: "root")
        }

        let one = renders.render(tree(.rotate(90).translate(100, 0)))
        let properties = try XCTUnwrap(one.child("one")?.properties)

        // The move came AFTER the turn, so it is a plain hundred to the right.
        XCTAssertEqual(properties[.rotation]?.number ?? 0, 90, accuracy: 0.000001)
        XCTAssertEqual(properties[.translationX]?.number ?? 0, 100, accuracy: 0.000001)
        XCTAssertEqual(properties[.translationY]?.number ?? 1, 0, accuracy: 0.000001)
        XCTAssertEqual(properties[.scaleX]?.number ?? 0, 1, accuracy: 0.000001)
        XCTAssertEqual(properties[.scaleY]?.number ?? 0, 1, accuracy: 0.000001)

        // Written first, the same move is swung round by the turn - and grown
        // by a sizing after it, because each part happens to the whole of what
        // came before.
        let other = Renders()
            .render(tree(.translate(100, 0).rotate(90).scale(2)))
        let swung = try XCTUnwrap(other.child("one")?.properties)

        XCTAssertEqual(swung[.rotation]?.number ?? 0, 90, accuracy: 0.000001)
        XCTAssertEqual(swung[.translationX]?.number ?? 1, 0, accuracy: 0.000001)
        XCTAssertEqual(swung[.translationY]?.number ?? 0, 200, accuracy: 0.000001)
        XCTAssertEqual(swung[.scaleX]?.number ?? 0, 2, accuracy: 0.000001)
        XCTAssertEqual(swung[.scaleY]?.number ?? 0, 2, accuracy: 0.000001)
    }

    /// A CHANGED TRANSFORM TRAVELS: what it writes is five ordinary
    /// interpolable properties, so the differ gives each changed one a
    /// transitions entry like any other value - lane by lane, at the
    /// application's motion.
    func testAChangedTransformTravels() throws {
        let renders = Renders()

        func tree(_ built: ViewTransform) -> Node {
            stack([Text("x").transform(built).id("one").node], id: "root")
        }

        renders.render(tree(.identity))
        let patch = try XCTUnwrap(renders.render(tree(.rotate(45).scale(2))).child("one"))

        for prop in [PropertyKey.rotation, .scaleX, .scaleY] {
            let travel = patch.describedMotions[prop]
            XCTAssertEqual(travel?.law, .standard, "\(prop) travels")
        }

        // The moves did not change, so they are not on the message at all.
        XCTAssertNil(patch.properties[.translationX])
        XCTAssertNil(patch.describedMotions[.translationX])
    }

    /// THE ONE CHAIN THE FIVE PROPERTIES CANNOT CARRY WHOLE is a one-axis
    /// sizing of a view turned EARLIER, which slants it into a parallelogram
    /// no platform here has a property to draw. The turn, the move and both
    /// sizes are kept; the slant alone is left out - and this test is the
    /// statement of that limit.
    func testAOneAxisSizingOfATurnedViewKeepsEverythingButTheSlant() throws {
        let renders = Renders()

        let patch = renders.render(stack([
            Text("x").transform(.rotate(45).scaleX(2)).id("one").node,
        ], id: "root"))

        let properties = try XCTUnwrap(patch.child("one")?.properties)

        // The across axis of the turned view, doubled: its direction is what
        // the rotation reads back, its length the width.
        XCTAssertEqual(properties[.rotation]?.number ?? 0, 26.5650511770780, accuracy: 0.000001)
        XCTAssertEqual(properties[.scaleX]?.number ?? 0, 1.5811388300842, accuracy: 0.000001)
        XCTAssertEqual(properties[.scaleY]?.number ?? 0, 1.2649110640674, accuracy: 0.000001)
    }

    /// A TRANSFORM WRITTEN OVER ONE OF ITS FIVE STANDS, and the library says so: `.transform` writes the rotation a
    /// `.rotation` before it wrote.
    func testATransformWrittenOverOneOfItsFiveStandsAndSaysSo() throws {
        let renders = Renders()

        let patch = renders.render(stack([
            Text("x").rotation(10).transform(.rotate(30)).id("one").node,
        ], id: "root"))

        XCTAssertEqual(try XCTUnwrap(patch.child("one")?.properties[.rotation]?.number), 30, accuracy: 0.000001)
        XCTAssertTrue(hasComplained("`.transform` writes the view's `rotation` too"))
    }

    /// EVERY PART IS ALSO A STARTING POINT, and it has to mean the same thing
    /// as the part written onto a view as it was drawn - seven one-line statics
    /// beside seven instance methods of the same names being exactly where a
    /// `scaleX` delegating to `scaleY` would sit unnoticed.
    func testAPartWrittenFirstIsThePartWrittenOnAViewAsItWasDrawn() {
        let plain = ViewTransform.identity

        XCTAssertEqual(ViewTransform.translate(10, 20), plain.translate(10, 20))
        XCTAssertEqual(ViewTransform.rotate(14), plain.rotate(14))
        XCTAssertEqual(ViewTransform.scale(0.5), plain.scale(0.5))
        XCTAssertEqual(ViewTransform.scaleX(0.5), plain.scaleX(0.5))
        XCTAssertEqual(ViewTransform.scaleY(0.5), plain.scaleY(0.5))
        XCTAssertEqual(ViewTransform.turn(40), plain.turn(40))
        XCTAssertEqual(ViewTransform.tilt(40), plain.tilt(40))

        // And the two sizings are about different sides, which is the mistake
        // the check above exists to catch.
        XCTAssertNotEqual(ViewTransform.scaleX(0.5), ViewTransform.scaleY(0.5))
        XCTAssertNotEqual(ViewTransform.turn(40), ViewTransform.tilt(40))
    }

    /// A TURN IS DRAWN FLAT, and that is what makes it mean the same picture
    /// everywhere: a rectangle turned by an angle is a rectangle cos(angle) as
    /// wide. `.rotationY` is the other reading of a turn, and every platform
    /// projects that one through a camera it chooses for itself.
    func testATurnIsWhatATurnedRectangleLooksLike() {
        let renders = Renders()

        let patch = renders.render(stack([
            Text("x").transform(.turn(60).tilt(60)).id("one").node,
        ], id: "root"))

        let properties = patch.child("one")?.properties

        XCTAssertEqual(properties?[.scaleX]?.number ?? 0, 0.5, accuracy: 0.0005)
        XCTAssertEqual(properties?[.scaleY]?.number ?? 0, 0.5, accuracy: 0.0005)

        // Past its own edge a view is showing its back, which is not a picture
        // this can make - so the turn stops there rather than folding through.
        let past = Renders().render(stack([
            Text("x").transform(.turn(200)).id("one").node,
        ], id: "root"))

        XCTAssertEqual(past.child("one")?.properties[.scaleX]?.number ?? 1, 0, accuracy: 0.0005)
    }

    // ---- The patch ----------------------------------------------------------

    /// THE ORDINARY CASE. A value that simply changed is the motion almost
    /// every motion in an application is - nobody started it and nobody waits
    /// for it.
    ///
    /// Two renders, because a motion is what a CONTINUING element does: the
    /// first describes the panel and carries none, the second changes one
    /// number and carries the animation to it - that number, its one transition
    /// at the application's motion, and nothing else.
    func testAValueThatTravelsCarriesItsAnimationAndNothingElse() {
        let differ = Differ()

        let first = differ.reconcile(nil, with: panel(1))
        XCTAssertEqual(first.patch.properties["opacity"], .number(1))
        XCTAssertTrue(first.patch.subtree.allSatisfy(\.describedMotions.isEmpty), "a new element travels nowhere")

        let moved = differ.reconcile(first.node, with: panel(0.25)).patch
        XCTAssertEqual(moved.properties, ["opacity": .number(0.25)])
        XCTAssertEqual(moved.describedMotions, ["opacity": HostDescribedMotion(law: .standard)])
        XCTAssertTrue(moved.children.isEmpty, "the label under it says nothing")
    }

    // ---- The vocabulary itself ---------------------------------------------

    /// Each kind carries only its own numbers: an eased motion its length and curve, a spring its response and
    /// damping, and the three that time nothing - none, the inherited one, an engine's own - none at all, each
    /// itself.
    func testEachKindCarriesOnlyItsOwnNumbers() {
        XCTAssertEqual(MotionLaw.eased(.milliseconds(400), curve: .cubicIn).kind, .eased(milliseconds: 400, curve: .cubicIn))
        XCTAssertEqual(
            MotionLaw.spring(response: .milliseconds(260), damping: 0.7).kind, .spring(milliseconds: 260, damping: 0.7))
        XCTAssertEqual([MotionLaw.none, .inherited, .custom].map(\.kind), [.none, .inherited, .custom])
        XCTAssertEqual([MotionLaw.none, .inherited, .custom].map(\.milliseconds), [0, 0, 0])
        XCTAssertEqual([MotionLaw.none, .inherited, .custom, .standard, .spring()].map(\.animates),
                       [false, false, false, true, true])
    }

    func testALengthIsKeptToTheMillisecond() {
        XCTAssertEqual(MotionLaw.eased(.seconds(1.25)).milliseconds, 1250)
        XCTAssertEqual(MotionLaw.spring(response: .milliseconds(260)).milliseconds, 260)
        XCTAssertEqual(MotionLaw.eased(.microseconds(1500)).milliseconds, 2, "to the nearest")
        XCTAssertEqual(Cadence.every(.seconds(2)).window, 2000)
    }

    /// An eased motion of no time - nought, or less - is no motion: one spelling for it.
    func testAnEasedMotionOfNoTimeIsNone() {
        XCTAssertEqual(MotionLaw.eased(.zero, curve: .cubicIn), .none)
        XCTAssertEqual(MotionLaw.eased(.milliseconds(-30)), .none, "nothing before none")
        XCTAssertNotEqual(MotionLaw.none, .inherited)
        XCTAssertNotEqual(MotionLaw.none, .custom)
    }

    func testInheritedResolves() {
        XCTAssertEqual(MotionLaw.inherited.resolved(against: .standard), .standard)
        XCTAssertEqual(MotionLaw.eased(.milliseconds(50)).resolved(against: .standard), .eased(.milliseconds(50)))
        XCTAssertEqual(MotionLaw.none.resolved(against: .standard), .none)
    }

    /// Every spring a motion admits answers numbers: at every moment each lane's value and speed are finite, and by
    /// the longest a spring animates it has landed - whatever the damping, however slow or snappy, however far it
    /// goes and however fast it sets out.
    func testEverySpringAMotionAdmitsAnswersNumbers() {
        let dampings = [0.05, 0.5, 0.999_999_9, 1, 1.000_000_1, 2, 10, 1e3, 1e6, 1e10, 1e100, 1e200, 1e307,
                        Double.greatestFiniteMagnitude]
        let responses: [Duration] = [.milliseconds(1), .milliseconds(300), .seconds(10)]
        let spans = [100, 1e100, 1e300, 1e307, Double.greatestFiniteMagnitude / 2]
        let speeds = [0, 2_000, 1e300, Double.greatestFiniteMagnitude]
        var wrong: [String] = []
        for damping in dampings {
            for response in responses {
                let motion = MotionLaw.spring(response: response, damping: damping)
                for span in spans {
                    for speed in speeds {
                        for elapsed in [0, 16, 250, 1_000, 9_999, MotionLawArithmetic.longest] {
                            let sample = MotionLawArithmetic.sample(
                                motion, elapsed: elapsed, from: [0, 0], destination: [span, -span], velocity: [speed, -speed])
                            if !(sample.value + sample.velocity).allSatisfy(\.isFinite) {
                                wrong.append("\(damping) \(response) \(span) \(speed) at \(elapsed): \(sample.velocity)")
                            }
                            if elapsed == MotionLawArithmetic.longest, !sample.rested || sample.value != [span, -span] {
                                wrong.append("\(damping) \(response) \(span) \(speed) has not landed by the longest")
                            }
                        }
                    }
                }
            }
        }
        XCTAssertEqual(wrong.count, 0, "\(wrong.prefix(5))")
    }

    /// An overdamped spring creeps towards its destination, the more slowly the more it is damped, and never
    /// past it.
    func testAnOverdampedSpringCreepsMoreSlowlyTheMoreItIsDamped() {
        let reached = [2.0, 10, 1e3, 1e8].map { damping in
            MotionLawArithmetic.sample(
                .spring(response: .milliseconds(300), damping: damping), elapsed: 300, from: [0], destination: [100],
                velocity: [0]).value[0]
        }
        XCTAssertEqual(reached, reached.sorted(by: >), "\(reached)")
        XCTAssertTrue(reached.allSatisfy { $0 > 0 && $0 < 100 }, "\(reached)")
    }

    /// A spring's damping is bought deliberately and never given away: half a
    /// card's worth of wobble is what a user reads as a mistake.
    func testASpringDoesNotOvershootUnlessItIsAskedTo() {
        XCTAssertEqual(MotionLaw.spring().kind, .spring(milliseconds: 300, damping: 1))

        // ASKED TO: damping under one is what overshoot IS, and the floor is
        // 0.05 rather than nought - a spring with no damping at all never
        // arrives; a damping that is no number is 1.
        XCTAssertEqual(MotionLaw.spring(damping: 0.4).kind, .spring(milliseconds: 300, damping: 0.4))
        XCTAssertEqual(MotionLaw.spring(damping: 0).kind, .spring(milliseconds: 300, damping: 0.05))
        XCTAssertEqual(MotionLaw.spring(damping: .nan).kind, .spring(milliseconds: 300, damping: 1))
    }

    /// A SPLIT AND AN INSET SAY WHICH PARTS OF A PLACE TRAVEL, as a stack does.
    func testSplitsAndInsetsSayWhichPartsOfAPlaceTravel() {
        let split = SplitView(.horizontal) {
            Text("Files")
            Text("Draft")
        }
        let inset = Text("Draft")
            .safeAreaInset(edge: .bottom) { Text("Tools") }

        for node in [
            split.motionLaw(.none, .size).node,
            inset.motionLaw(.none, .size).node,
        ] {
            let patch = Renders().render(node)
            XCTAssertEqual(patch.lanes, .place,
                           "\(node.type) ignored the size law")
        }
    }

    /// A SPLIT WHOSE LAW IS WITHDRAWN MOVES BY THE INHERITED ONE again.
    func testASplitCanGiveUpItsOwnMotion() {
        let renders = Renders()
        let split = SplitView(.horizontal) {
            Text("Files")
            Text("Draft")
        }
        renders.render(split.motionLaw(.none).node)
        let again = renders.render(split.node)

        XCTAssertEqual(again.layoutMotion?.law, MotionLaw.inherited,
                       "the split kept the withdrawn law")
    }

    /// A LAYOUT GONE TO ANOTHER PARENT IS TOLD ITS LAW AS IT IS SAID AGAIN.
    func testAScopedMoveResetsTheRememberedLayoutLaw() throws {
        let renders = Renders()

        func tree(_ stage: Int) -> Node {
            HStack {
                VStack {
                    if stage == 0 {
                        Grid { Text("Draft") }
                            .motionLaw(.none).id("panel")
                    }
                }
                VStack {
                    if stage != 0 {
                        Grid { Text("Draft") }
                            .motionLaw(stage == 1 ? .inherited : .none)
                            .id("panel")
                    }
                }
            }
            .identityScope(keeping: ["panel"]).node
        }

        renders.render(tree(0))
        let move = renders.render(tree(1))
        let moved = try XCTUnwrap(move.subtree.first { $0.type == .grid })
        XCTAssertTrue(moved.scopedIdentity)
        XCTAssertNil(moved.layoutMotion)

        let remembered = try XCTUnwrap(
            renders.elements.first { $0.type == .grid })
        XCTAssertEqual(remembered.law, MotionLaw.inherited)
        XCTAssertEqual(remembered.lanes, .all)

        let next = renders.render(tree(2))
        XCTAssertEqual(next.subtree.first {
            $0.type == .grid
        }?.layoutMotion?.law, MotionLaw.none,
                       "the grid was never told to stop animating")
    }

    /// WHAT THE APPLICATION'S LAW IS, IS NO LAYOUT'S OWN: one that says nothing says nothing under a law of none too.
    func testALayoutSaysNothingOfTheApplicationsStillness() {
        let split = SplitView(.horizontal) {
            Text("Files")
            Text("Draft")
        }
        let inset = Text("Draft").safeAreaInset(edge: .bottom) { Text("Tools") }
        for node in [split.node, inset.node, VStack { Text("Draft") }.node] {
            XCTAssertNil(Renders().render(node, law: .none).layoutMotion,
                         "\(node.type) keeps the application's law as its own")
        }
    }

    private struct Panels: View {
        var body: some View {
            SplitView(.horizontal) {
                Text("Files")
                Text("Draft")
            }
        }
    }

    /// A SPLIT MADE WHILE NOTHING MOVED MOVES once the application's law is turned on, though its view is carried.
    func testACarriedSplitFollowsTheApplicationsLawTurnedOn() throws {
        let renders = Renders()
        let tree = { VStack { Panels() }.node }
        renders.render(tree(), law: .none)
        renders.render(tree(), law: .standard)
        let split = try XCTUnwrap(renders.elements.first { $0.type == .splitView })
        XCTAssertEqual(split.lanes, .all, "the split never moves again")
    }

    /// A VIEW THAT GIVES UP ITS OWN LAW MOVES AS THE APPLICATION DOES again, whatever it is.
    func testAnyViewCanGiveUpItsOwnMotion() {
        let renders = Renders()
        renders.render(Text("x").motionLaw(.none).id("l").node)
        let again = renders.render(Text("x").id("l").node)
        XCTAssertEqual(again.layoutMotion?.law, MotionLaw.inherited, "the text kept the withdrawn law")
    }

    /// A PLACE THAT SNAPS LEAVES THE SIZES THEIR LAW.
    func testSnappingOnlyTheCornerLeavesTheSizesTheirLaw() throws {
        let split = SplitView(.horizontal) {
            Text("Files")
            Text("Draft")
        }
        let inset = Text("Draft")
            .safeAreaInset(edge: .bottom) { Text("Tools") }

        for node in [
            split.motionLaw(.none, .place).node,
            inset.motionLaw(.none, .place).node,
            VStack { Text("Draft") }.motionLaw(.none, .place).node
        ] {
            let motion = try XCTUnwrap(Renders().render(node).layoutMotion)
            XCTAssertEqual(motion.lanes, [.width, .height])
            XCTAssertEqual(motion.law, MotionLaw.inherited,
                           "\(node.type) stopped the sizes with the corner")
        }

        let own = MotionLaw.spring(response: .milliseconds(260))
        let patch = Renders().render(
            split.motionLaw(own).motionLaw(.none, .place).node)
        XCTAssertEqual(patch.layoutMotion?.law, own)
    }

    /// A LAW FOR THE PLACE ALONE STAYS ONE as a view gives up its own.
    func testWithdrawingABaseLawLeavesASelectiveLawSelective() {
        let renders = Renders()
        let fresh = Text("Draft").motionLaw(.spring(), .place).id("d")
        XCTAssertNil(Renders().render(fresh.node).layoutMotion)

        renders.render(Text("Draft").motionLaw(.none).id("d").node)
        let again = renders.render(fresh.node)

        XCTAssertEqual(again.layoutMotion?.law, MotionLaw.inherited,
                       "a translation law became the text's visibility law")
        XCTAssertEqual(again.lanes, .all)
    }

    /// AN APPLICATION THAT SAYS NO LAW OF ITS OWN MOVES BY THE STANDARD ONE.
    func testTheApplicationInheritsTheStandardLaw() {
        let renders = Renders()
        renders.render(panel(1), law: .inherited)
        let patch = renders.render(panel(0.5), law: .inherited)

        XCTAssertEqual(patch.describedMotions[.opacity]?.law, .standard,
                       "the application passed on an unresolved law")
    }

    /// A LAW FOR ALL IS A LAW FOR A VALUE OF NO GROUP TOO.
    func testAllIncludesProgressWhichHasNoNarrowerGroup() {
        let renders = Renders()

        func bar(_ progress: Double) -> Node {
            ProgressBar(progress)
                .motionLaw(.none, .all)
                .motionLaw(.spring(), .opacity)
                .id("progress").node
        }

        renders.render(bar(0.2))
        let changed = renders.render(bar(0.8))
        let key = ProgressBarContract.progress.token

        XCTAssertEqual(changed.properties[key], .number(0.8))
        XCTAssertNil(changed.describedMotions[key],
                     "all overlooked the ungrouped progress fraction")
    }
}
