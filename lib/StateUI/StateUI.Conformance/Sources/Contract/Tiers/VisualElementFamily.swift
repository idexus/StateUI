// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `VisualElementContract` on a host: what every view is as the tree says, the tree changing it - shown or not, how
/// opaque, taking input or not, its size and the bounds it is held to, what assistive technology meets of it, its
/// background, its direction, how it is moved, turned and scaled, where it stands in depth, a press let through it,
/// the frame it reports into a state, the keyboard's coming and going, and the style it names - each case made for
/// every element wearing the tier.
@_spi(Host) public enum VisualElementFamily: ConformanceFamily {
    public static let name = "VisualElement"

    public static var cases: [ConformanceCase] { written.proving(VisualElementContract.self) }

    /// Every case written for the contract: its own members, and a tier's its family takes up.
    @MainActor static var written: [ConformanceCase] {
        Specimens.wearing(VisualElementContract.self).flatMap { element -> [ConformanceCase] in
            let held: [ConformanceCase] = [
                shown(element), opacity(element), enabled(element), sized(element), bounded(element), toItsMost(element),
                reachable(element), framed(element), drawnFramed(element), styled(element), layered(element),
                headed(element), leftOutAsMade(element),
                MemberCases.holds(VisualElementContract.accessibilityLabel, on: element, "Confirm", then: "Save"),
                MemberCases.holds(VisualElementContract.accessibilityHint, on: element, "Saves the form", then: "Saves it all"),
                MemberCases.holds(VisualElementContract.accessibilityRole, on: element, .button, then: .adjustable),
                MemberCases.holds(VisualElementContract.accessibilityValue, on: element, "3 of 5", then: "4 of 5"),
                readerActed(element), readerStepped(element),
                MemberCases.holds(VisualElementContract.tooltip, on: element, "Saves the draft", then: "Saves every draft"),
                MemberCases.holds(VisualElementContract.accessibilityHeading, on: element, .h2, then: .h3),
                MemberCases.holds(VisualElementContract.accessibilityPresence, on: element, .element, then: .hidden, with: named),
                MemberCases.holds(
                    VisualElementContract.accessibilityPresence, on: element, .element, then: .hiddenWithContents,
                    with: named, aspect: "leavesWhatItHoldsOut"),
                MemberCases.holds(BackgroundElementContract.background, on: element, .color(.red), then: .color(.blue)),
                MemberCases.holds(VisualElementContract.layoutDirection, on: element, .leftToRight, then: .rightToLeft),
                MemberCases.holds(VisualElementContract.pivotX, on: element, 0.5, then: 0, with: turned),
                MemberCases.holds(VisualElementContract.pivotY, on: element, 0.5, then: 1, with: turned),
                MemberCases.holds(VisualElementContract.rotation, on: element, 0, then: 30),
                MemberCases.holds(VisualElementContract.rotationX, on: element, 0, then: 20),
                MemberCases.holds(VisualElementContract.rotationY, on: element, 0, then: 20),
                MemberCases.holds(VisualElementContract.scale, on: element, 1, then: 2),
                MemberCases.holds(VisualElementContract.scaleX, on: element, 1, then: 1.5),
                MemberCases.holds(VisualElementContract.scaleY, on: element, 1, then: 0.5),
                MemberCases.holds(VisualElementContract.translationX, on: element, 0, then: 10),
                MemberCases.holds(VisualElementContract.translationY, on: element, 0, then: -10),
            ]
            let answered: [ConformanceCase] = answeringByGestures.contains(element) ? [answering(element)] : []
            let laidOut: [ConformanceCase] = layouts.contains(element)
                ? [directingItsChild(element), bringingBack(element)] : []
            let boxed: [ConformanceCase] = boxes.contains(element) ? [blurredOrGlass(element)] : []
            let material: [ConformanceCase] = element == "Stack" ? [followsAMaterial] : []
            let headedLater: [ConformanceCase] = element == "Text" ? [headedByAState(element)] : []
            let transformed: [ConformanceCase] = element == "Rectangle"
                ? [placedUnderATransform, reachedWhereDrawn, deafWhileFading, followsABoundVisibility] : []
            return held + answered + laidOut + boxed + boxFilled(element) + material + headedLater + transformed
                + namedOverItsWords(element)
        }
    }

    /// A control of a form that shows words of its own - a toggle, on, and a button - is named by the author's label
    /// over them.
    @MainActor
    private static func namedOverItsWords(_ element: String) -> [ConformanceCase] {
        let toggle = Specimens.forms[ToggleContract.name, default: []].contains(element)
        guard toggle || Specimens.forms[ButtonContract.name, default: []].contains(element) else { return [] }
        let worded: [any Worn] = [Write(TextElementContract.text, "Words")]
            + (toggle ? [Write(ToggleElementContract.isOn, true)] : [])
        return [MemberCases.holds(VisualElementContract.accessibilityLabel, on: element, "Confirm", then: "Save",
                                  with: worded, aspect: "namesItOverItsWords")]
    }

    /// A transform moves what is drawn, never the frame: a rectangle moved and sized, and one in a moved layout, say
    /// where their layouts placed them - in their parent, and in the window at their layout's corner.
    @MainActor
    static var placedUnderATransform: ConformanceCase {
        ConformanceCase("Rectangle.aTransformMovesWhatIsDrawnNotItsFrame", proves: [
            VerdictSubject(VisualElementContract.translationX, on: "Rectangle"),
            VerdictSubject(VisualElementContract.scale, on: "Rectangle"),
        ], needs: [VerdictSubject(ViewContract.layoutFrame, on: "Rectangle")]) { s in
            let outer = Received<[Double]>(), moved = Received<[Double]>()
            let held = Received<[Double]>(), inner = Received<[Double]>()
            s.start {
                VStack {
                    Rectangle().fill(.red).width(40).height(20).translationX(50).scale(2)
                        .hearsLayoutFrame { moved.values.append($0) }
                    VStack {
                        Rectangle().fill(.blue).width(40).height(20)
                            .hearsLayoutFrame { inner.values.append($0) }
                    }
                    .translationX(30)
                    .hearsLayoutFrame { held.values.append($0) }
                }
                .alignment(horizontal: .start, vertical: .top)
                .hearsLayoutFrame { outer.values.append($0) }
            }
            s.settle { [outer, moved, held, inner].allSatisfy { !$0.values.isEmpty } }
            s.turn()
            // A report's corner in the window: its fifth and sixth numbers.
            @MainActor func corner(_ heard: Received<[Double]>) -> [Double] {
                heard.values.last.map { [$0[4], $0[5]] } ?? []
            }
            let layout = corner(outer), place = held.values.last.map(ViewFrameReport.place) ?? []

            s.expect(moved.values.last.map(ViewFrameReport.place), [0, 0, 40, 20], "where placed in its parent, as large")
            s.expect(corner(moved), layout, "in the window at its layout's corner")
            let unmoved = layout.count == 2 && place.count == 4 ? [layout[0] + place[0], layout[1] + place[1]] : []
            s.expect(corner(inner), unmoved, "in a moved layout, where that layout stands in the window unmoved")
        }
    }

    /// A view drawn away from where its layout placed it takes a press where it is drawn, and none where it was placed
    /// and nothing is drawn: a point read of its laid-out rectangle, no transform in it.
    @MainActor
    static var reachedWhereDrawn: ConformanceCase {
        ConformanceCase("Rectangle.takesAPressWhereItIsDrawn", proves: [
            VerdictSubject(VisualElementContract.translationX, on: "Rectangle"),
        ]) { s in
            s.start {
                VStack {
                    Rectangle().fill(.red).width(40).height(20).translationX(60).alignment(horizontal: .start).id("moved")
                }
                .width(200)
                .height(100)
                .alignment(horizontal: .start, vertical: .top)
            }
            let moved = try s.element("moved")
            try s.settle { try s.reaches(moved, at: Point(x: 80, y: 10)) }
            s.expect(try s.reaches(moved, at: Point(x: 80, y: 10)), true, "where it is drawn")
            s.expect(try s.reaches(moved, at: Point(x: 20, y: 10)), false, "where it was placed and nothing is drawn")
        }
    }

    /// A view fading out is reached by no press while it is still drawn, so a press in the meantime goes to what
    /// stands behind it or arrives in its place; shown again as it fades, a press reaches it again.
    @MainActor
    static var deafWhileFading: ConformanceCase {
        ConformanceCase("Rectangle.answersNoPressWhileItFadesOut", proves: [
            VerdictSubject(VisualElementContract.isVisible, on: "Rectangle"),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: true)
            s.start {
                VStack {
                    Rectangle().fill(.red).width(80).height(40).isVisible(shown.wrappedValue)
                        .motionLaw(.eased(.seconds(5), curve: .linear)).id("fading")
                    Button("Hide") { shown.wrappedValue = false }.id("hide")
                    Button("Show") { shown.wrappedValue = true }.id("show")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let view = try s.element("fading")
            try s.settle { try s.reaches(view, at: Point(x: 40, y: 20)) }
            s.expect(try s.reaches(view, at: Point(x: 40, y: 20)), true, "a press reaches it")

            try s.perform(.activate, on: s.element("hide"))
            try s.settle { try s.reaches(view, at: Point(x: 40, y: 20)) == false }
            s.expect(try s.held(VisualElementContract.isVisible, on: view), true, "still drawn as it fades")
            s.expect(try s.reaches(view, at: Point(x: 40, y: 20)), false, "and reached by no press")

            try s.perform(.activate, on: s.element("show"))
            try s.settle { try s.reaches(view, at: Point(x: 40, y: 20)) }
            s.expect(try s.reaches(view, at: Point(x: 40, y: 20)), true, "shown again as it fades, a press reaches it")
        }
    }

    /// A view whose visibility is a state's, `$x`, hides as one the tree describes - still drawn while it fades, then
    /// gone - and the state shows it again.
    @MainActor
    static var followsABoundVisibility: ConformanceCase {
        ConformanceCase("Rectangle.isVisible.followsABoundState", proves: [
            VerdictSubject(VisualElementContract.isVisible, on: "Rectangle"),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: true)
            s.start {
                VStack {
                    Rectangle().fill(.red).width(80).height(40).isVisible(shown.projectedValue)
                        .motionLaw(.eased(.milliseconds(600), curve: .linear)).id("fading")
                    Button("Hide") { shown.wrappedValue = false }.id("hide")
                    Button("Show") { shown.wrappedValue = true }.id("show")
                }
            }
            let view = try s.element("fading")
            s.expect(try s.held(VisualElementContract.isVisible, on: view), true, "shown as the state says")

            try s.perform(.activate, on: s.element("hide"))
            s.expect(try s.held(VisualElementContract.isVisible, on: view), true, "still drawn as it fades")
            try s.settle { try s.held(VisualElementContract.isVisible, on: view) == false }
            s.expect(try s.held(VisualElementContract.isVisible, on: view), false, "gone once it faded")

            try s.perform(.activate, on: s.element("show"))
            try s.settle { try s.held(VisualElementContract.isVisible, on: view) == true }
            s.expect(try s.held(VisualElementContract.isVisible, on: view), true, "shown again by the state")
        }
    }

    /// The views whose only answer to the hand is the View tier's gestures: what disabling one stops is what it hears
    /// of them.
    static let answeringByGestures: Set<String> = [
        "Spinner", "Capsule", "Ellipse", "Surface", "Grid", "SplitView", "Stack", "Image", "Line", "Path", "Polygon",
        "Polyline", "ProgressBar", "Rectangle", "Spacer", "Text", "ZStack",
    ]

    /// The layouts, a spacer and a surface drawing their own box, whose background may be a blur or glass.
    static let boxes: Set<String> = ["Surface", "Grid", "Stack", "Layout", "Spacer", "ZStack"]

    /// A box's background is the blur the tree gives it and then the glass it changes it to - or what stands in for
    /// the glass, the blur as clear as it is, whose color a host that blurs nothing paints.
    @MainActor
    static func blurredOrGlass(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).background.showsABlurOrGlassOrWhatStandsInForIt", proves: [
            VerdictSubject(BackgroundElementContract.background, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: Material.blur(.thin))
            let changed = Material.glass(.clear)
            s.start {
                Specimens.page(element, Words.on(element) + [Write(BackgroundElementContract.background, value.wrappedValue)],
                               beside: [Button("Change") { value.wrappedValue = changed }.id("change")])
            }
            let specimen = try s.specimen(element)
            @MainActor func shows(_ wanted: Material) throws -> Bool {
                let held = try s.held(BackgroundElementContract.background, on: specimen)
                return held == wanted || held == wanted.withoutGlass
            }
            s.expect(try shows(.blur(.thin)), true, "the blur the tree gave")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try shows(changed) }
            s.expect(try shows(changed), true, "the glass the tree changed it to, or the blur standing in for it")
        }
    }

    /// A box's background follows the material state handed to it as `$x` - a material's channel.
    @MainActor
    static var followsAMaterial: ConformanceCase {
        ConformanceCase("Stack.background.followsAMaterialState", proves: [
            VerdictSubject(BackgroundElementContract.background, on: "Stack"),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let (first, second) = (Material.color(Color(hex: 0x0F766E)), Material.color(Color(hex: 0x512BD4)))
            let value = State(wrappedValue: first)
            s.start {
                VStack {
                    Button("Change") { value.wrappedValue = second }.id("change")
                    VStack { Text("Box") }.background(value.projectedValue).id("specimen")
                }
            }
            let specimen = try s.element("specimen")
            try s.settle { try s.held(BackgroundElementContract.background, on: specimen) == first }
            s.expect(try s.held(BackgroundElementContract.background, on: specimen), first, "the material the state holds")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(BackgroundElementContract.background, on: specimen) == second }
            s.expect(try s.held(BackgroundElementContract.background, on: specimen), second, "the material written into it")
        }
    }

    /// A screen reader performs the element's actions by their words, each reaching the element as the one it is.
    @MainActor
    static func readerActed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).performsAScreenReadersActions", proves: [
            VerdictSubject(VisualElementContract.accessibilityActionPerformed, on: element),
            VerdictSubject(VisualElementContract.accessibilityActions, on: element),
        ]) { s in
            let performed = Received<String>()
            s.start {
                Specimens.view(element, [
                    Write(VisualElementContract.accessibilityActions, ["Archive", "Delete"]),
                    Hear(VisualElementContract.accessibilityActionPerformed) { performed.values.append($0) },
                ])
            }
            let view = try s.element("specimen")

            try s.perform(.performAccessibilityAction("Delete"), on: view)
            s.settle { performed.values == ["Delete"] }
            s.expect(performed.values, ["Delete"], "the action performed")
            try s.perform(.performAccessibilityAction("Archive"), on: view)
            s.settle { performed.values == ["Delete", "Archive"] }
            s.expect(performed.values, ["Delete", "Archive"], "the other")
        }
    }

    /// A screen reader steps the element up and down where it says it is adjustable.
    @MainActor
    static func readerStepped(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isSteppedByAScreenReader", proves: [
            VerdictSubject(VisualElementContract.accessibilityAdjusted, on: element),
        ], needs: [VerdictSubject(VisualElementContract.accessibilityRole, on: element)]) { s in
            let stepped = Received<AccessibilityAdjustment>()
            s.start {
                Specimens.view(element, [
                    Write(VisualElementContract.accessibilityRole, .adjustable),
                    Hear(VisualElementContract.accessibilityAdjusted) { stepped.values.append($0) },
                ])
            }
            let view = try s.element("specimen")

            try s.perform(.adjust(.increment), on: view)
            s.settle { stepped.values == [.increment] }
            s.expect(stepped.values, [.increment], "a step up")
            try s.perform(.adjust(.decrement), on: view)
            s.settle { stepped.values == [.increment, .decrement] }
            s.expect(stepped.values, [.increment, .decrement], "and a step down")
        }
    }

    /// The views holding others: their `isEnabled` is their branch's, and they lay their child out in their direction.
    static let layouts: Set<String> = ["Grid", "Stack", "Layout", "ScrollView", "ZStack"]

    /// A view is shown or not as the tree says, and hides when the tree says so.
    @MainActor
    static func shown(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isShownAsTheTreeSays", proves: [
            VerdictSubject(VisualElementContract.isVisible, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let shown = State(wrappedValue: true)
            s.start(reducesMotion: true) {
                Specimens.page(element, [Write(VisualElementContract.isVisible, shown.wrappedValue)], beside: [
                    Button("Hide") { shown.wrappedValue = false }.id("change"),
                ])
            }
            let view = try s.specimen(element)
            s.expect(try s.held(VisualElementContract.isVisible, on: view), true)

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(VisualElementContract.isVisible, on: view) == false }
            s.expect(try s.held(VisualElementContract.isVisible, on: view), false)
        }
    }

    /// A view stands in front of a sibling it overlaps or behind it as its `zIndex` says, whatever the order they
    /// were written in - as its toolkit draws them.
    @MainActor
    static func layered(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsInTheDepthTheTreeSays", proves: [
            VerdictSubject(VisualElementContract.zIndex, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let depth = State(wrappedValue: 1)
            s.start(reducesMotion: true) {
                VStack {
                    ZStack {
                        Specimens.view(element, [Write(VisualElementContract.zIndex, depth.wrappedValue)])
                        Rectangle()
                            .fill(.blue)
                            .id("cover")
                    }
                    .width(120).height(80).id("layers")
                    Button("Lower") { depth.wrappedValue = -1 }.id("change")
                }
            }
            let (layers, specimen, cover) = (try s.element("layers"), try s.specimen(element), try s.element("cover"))
            s.expect(try s.drawingOrder(of: layers), [cover.id, specimen.id], "in front of the box written after it")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.drawingOrder(of: layers) == [specimen.id, cover.id] }
            s.expect(try s.drawingOrder(of: layers), [specimen.id, cover.id], "behind it, lowered")
        }
    }

    /// A view is as opaque as the tree says, and changes as the tree does.
    @MainActor
    static func opacity(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isAsOpaqueAsTheTreeSays", proves: [
            VerdictSubject(VisualElementContract.opacity, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let opacity = State(wrappedValue: 0.5)
            s.start(reducesMotion: true) {
                Specimens.page(element, [Write(VisualElementContract.opacity, opacity.wrappedValue)], beside: [
                    Button("Fade") { opacity.wrappedValue = 0.25 }.id("change"),
                ])
            }
            let view = try s.specimen(element)
            s.expect(try s.held(VisualElementContract.opacity, on: view), 0.5, within: 0.01)

            try s.perform(.activate, on: s.element("change"))
            try s.settle { abs((try s.held(VisualElementContract.opacity, on: view) ?? 0) - 0.25) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: view), 0.25, within: 0.01)
        }
    }

    /// A view is a heading to assistive technology where the tree makes it one, whatever level it says, and is none
    /// where the tree says none.
    @MainActor
    static func headed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isAHeadingWhereTheTreeSays", proves: [
            VerdictSubject(VisualElementContract.accessibilityHeading, on: element),
        ]) { s in
            s.start {
                VStack {
                    Specimens.view(element, [Write(VisualElementContract.accessibilityHeading, .h2)], id: "heading")
                    Specimens.view(element, [Write(VisualElementContract.accessibilityHeading, .none)], id: "plain")
                }
            }
            s.expect(try s.isHeading(s.element("heading")), true, "made a heading")
            s.expect(try s.isHeading(s.element("plain")), false, "made plain")
        }
    }

    /// A view a state makes a heading is met as one by assistive technology, and as none again once the state says
    /// none: the same element, what it is to a screen reader written again.
    @MainActor
    static func headedByAState(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isAHeadingWhileAStateSays", proves: [
            VerdictSubject(VisualElementContract.accessibilityHeading, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let heading = State(wrappedValue: false)
            s.start {
                Specimens.page(element, [Write(VisualElementContract.accessibilityHeading, heading.wrappedValue ? .h1 : .none)],
                               beside: [Button("Change") { heading.wrappedValue.toggle() }.id("change")])
            }
            let specimen = try s.specimen(element)
            s.expect(try s.isHeading(specimen), false, "made plain")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.isHeading(specimen) }
            s.expect(try s.isHeading(specimen), true, "a heading once the state says so")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try !s.isHeading(specimen) }
            s.expect(try s.isHeading(specimen), false, "none again once it says none")
        }
    }

    /// An element left out as it is made stays out once its window is shown, words of its own or none, and one met
    /// as it is made is met: what an application writes from the start is what assistive technology finds.
    @MainActor
    static func leftOutAsMade(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isLeftOutAsItIsMade", proves: [
            VerdictSubject(VisualElementContract.accessibilityPresence, on: element),
        ]) { s in
            s.start {
                VStack {
                    Specimens.view(element, named + [Write(VisualElementContract.accessibilityPresence, .hiddenWithContents)],
                                   id: "out")
                    Specimens.view(element, named + [Write(VisualElementContract.accessibilityPresence, .element)], id: "met")
                }
            }
            let held = { (id: String) in try s.held(VisualElementContract.accessibilityPresence, on: s.element(id)) }
            try s.settle { try held("out") == .hiddenWithContents }
            s.expect(try held("out"), .hiddenWithContents, "left out as it was made")
            s.expect(try held("met"), .element, "met as it was made")
        }
    }

    /// A view the tree disables answers no tap, and answers once the tree enables it.
    @MainActor
    static func answering(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).answersNoTapWhileDisabled", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ViewContract.tapped, on: element)]) { s in
            let enabled = State(wrappedValue: false)
            let heard = Received<String>()
            s.start {
                VStack {
                    Specimens.view(element, [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(EnabledElementContract.isEnabled, enabled.wrappedValue),
                        HearBare(ViewContract.tapped) { heard.values.append("tapped") },
                    ])
                    Button("Enable") { enabled.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start)
            }
            let view = try s.element("specimen")

            try s.perform(.tap(count: 1), on: view)
            s.turn()
            s.expect(heard.values, [], "disabled, it answers no tap")

            try s.perform(.activate, on: s.element("change"))
            try s.settle {
                if heard.values.isEmpty { try s.perform(.tap(count: 1), on: view) }
                return !heard.values.isEmpty
            }
            s.expect(heard.values, ["tapped"], "enabled, it answers")
        }
    }

    /// A control in a layout the tree disables takes no input, and takes it again as the layout is enabled.
    @MainActor
    static func disablingItsBranch(_ layout: String) -> ConformanceCase {
        ConformanceCase("\(layout).disablesTheControlsInIt", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: layout),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(EnabledElementContract.isEnabled, on: "Button")]) { s in
            let enabled = State(wrappedValue: false)
            s.start {
                VStack {
                    Specimens.holding(layout, Button("Inside").id("inside"), [
                        Write(EnabledElementContract.isEnabled, enabled.wrappedValue),
                        Write(VisualElementContract.height, 60),
                    ])
                    Button("Enable") { enabled.wrappedValue = true }.id("change")
                }
            }
            let inside = try s.element("inside")
            s.expect(try s.held(EnabledElementContract.isEnabled, on: inside), false, "disabled with its layout")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(EnabledElementContract.isEnabled, on: inside) == true }
            s.expect(try s.held(EnabledElementContract.isEnabled, on: inside), true, "enabled with it")
        }
    }

    /// A layout left out of a screen reader's way with the button it holds, then left out alone - what it holds met
    /// again - then met itself again.
    @MainActor
    static func bringingBack(_ layout: String) -> ConformanceCase {
        ConformanceCase("\(layout).accessibilityPresence.bringsWhatItHoldsBack", proves: [
            VerdictSubject(VisualElementContract.accessibilityPresence, on: layout),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let presence = State(wrappedValue: AccessibilityPresence.hiddenWithContents)
            s.start {
                VStack {
                    Specimens.holding(layout, Button("Inside").id("inside"), [
                        Write(VisualElementContract.accessibilityPresence, presence.wrappedValue),
                    ])
                    Button("Bring back") {
                        presence.wrappedValue = presence.wrappedValue == .hiddenWithContents ? .hidden : .element
                    }.id("change")
                }
            }
            let specimen = try s.specimen(layout)
            let held = { try s.held(VisualElementContract.accessibilityPresence, on: specimen) }
            try s.settle { try held() == .hiddenWithContents }
            s.expect(try held(), .hiddenWithContents, "left out with the button it holds")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try held() == .hidden }
            s.expect(try held(), .hidden, "left out alone, the button it holds met again")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try held() == .element }
            s.expect(try held(), .element, "met itself again")
        }
    }

    /// A layout lays its child out in its direction, and again as the direction turns: a child at its start stands
    /// at its left, then at its right.
    @MainActor
    static func directingItsChild(_ layout: String) -> ConformanceCase {
        ConformanceCase("\(layout).placesItsChildInItsDirection", proves: [
            VerdictSubject(VisualElementContract.layoutDirection, on: layout),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ViewContract.layoutFrame, on: "Rectangle")]) { s in
            let room = State(wrappedValue: Rect(x: -1, y: 0, width: 0, height: 0))
            let direction = State(wrappedValue: LayoutDirection.leftToRight)
            s.start {
                VStack {
                    Specimens.holding(
                        layout,
                        Rectangle()
                            .fill(.red)
                            .width(60)
                            .height(30)
                            .alignment(horizontal: .start, vertical: .top)
                            .samples(\.layoutFrame, into: room.projectedValue),
                        [
                            Write(VisualElementContract.layoutDirection, direction.wrappedValue),
                            Write(VisualElementContract.width, 200), Write(VisualElementContract.height, 100),
                        ])
                    Button("Turn") { direction.wrappedValue = .rightToLeft }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            s.settle { room.wrappedValue.x == 0 }
            s.expect(room.wrappedValue, Rect(x: 0, y: 0, width: 60, height: 30), "left to right, at its left")
            try s.perform(.activate, on: s.element("change"))
            s.settle { room.wrappedValue.x == 140 }
            s.expect(room.wrappedValue, Rect(x: 140, y: 0, width: 60, height: 30), "right to left, at its right")
        }
    }

    /// A view takes input or not as the tree says: made taking none, then taking it, then stopping again.
    @MainActor
    static func enabled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).takesInputAsTheTreeSays", proves: [
            VerdictSubject(EnabledElementContract.isEnabled, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let enabled = State(wrappedValue: false)
            s.start(reducesMotion: true) {
                Specimens.page(element, [Write(EnabledElementContract.isEnabled, enabled.wrappedValue)], beside: [
                    Button("Change") { enabled.wrappedValue.toggle() }.id("change"),
                ])
            }
            let view = try s.specimen(element)
            s.expect(try s.held(EnabledElementContract.isEnabled, on: view), false, "made taking no input")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(EnabledElementContract.isEnabled, on: view) == true }
            s.expect(try s.held(EnabledElementContract.isEnabled, on: view), true)

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(EnabledElementContract.isEnabled, on: view) == false }
            s.expect(try s.held(EnabledElementContract.isEnabled, on: view), false)
        }
    }

    /// A drawn box's fill, where `element` is one (`BorderElementFamily.drawnBoxes`).
    @MainActor
    static func boxFilled(_ element: String) -> [ConformanceCase] {
        BorderElementFamily.drawnBoxes.contains(element) ? [BorderElementFamily.boxFilled(element)] : []
    }

    /// A view stands at the size the tree states.
    @MainActor
    static func sized(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsAtItsStatedSize", proves: [
            VerdictSubject(VisualElementContract.width, on: element), VerdictSubject(VisualElementContract.height, on: element),
        ], needs: [VerdictSubject(ViewContract.layoutFrame, on: element)]) { s in
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    ViewFamily.reporting(element, frames, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.height, 40),
                    ])
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 120, 40] }
            s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 120, 40], "x, y, width, height in its parent")
        }
    }

    /// A stated size is held to the bounds the tree sets it.
    @MainActor
    static func bounded(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).isHeldToTheBoundsTheTreeSets", proves: [
            VerdictSubject(VisualElementContract.maximumWidth, on: element),
            VerdictSubject(VisualElementContract.minimumWidth, on: element),
            VerdictSubject(VisualElementContract.maximumHeight, on: element),
            VerdictSubject(VisualElementContract.minimumHeight, on: element),
        ], needs: [VerdictSubject(ViewContract.layoutFrame, on: element)]) { s in
            let narrowed = Received<[Double]>()
            let widened = Received<[Double]>()
            s.start {
                VStack {
                    ViewFamily.reporting(element, narrowed, [
                        Write(VisualElementContract.width, 120), Write(VisualElementContract.maximumWidth, 60),
                        Write(VisualElementContract.height, 20), Write(VisualElementContract.minimumHeight, 50),
                    ], id: "narrowed")
                    ViewFamily.reporting(element, widened, [
                        Write(VisualElementContract.width, 20), Write(VisualElementContract.minimumWidth, 50),
                        Write(VisualElementContract.height, 120), Write(VisualElementContract.maximumHeight, 60),
                    ], id: "widened")
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            s.settle {
                narrowed.values.last.map(ViewFrameReport.size) == [60, 50] && widened.values.last.map(ViewFrameReport.size) == [50, 60]
            }
            s.expect(narrowed.values.last.map(ViewFrameReport.size), [60, 50], "no wider than its maximum, no lower than its minimum")
            s.expect(widened.values.last.map(ViewFrameReport.size), [50, 60], "no narrower than its minimum, no taller than its maximum")
        }
    }

    /// A view filling its slot stops at its most in the slot's middle: across a stack 200 wide, down a grid's cell
    /// 100 high - filling as told, whatever it does unsaid (a link stands at its words).
    @MainActor
    static func toItsMost(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).fillsItsSlotUpToItsMost", proves: [
            VerdictSubject(VisualElementContract.maximumWidth, on: element),
            VerdictSubject(VisualElementContract.maximumHeight, on: element),
        ], needs: [
            VerdictSubject(ViewContract.layoutFrame, on: element), VerdictSubject(ViewContract.horizontalAlignment, on: element),
            VerdictSubject(ViewContract.verticalAlignment, on: element),
        ]) { s in
            let across = Received<[Double]>()
            let down = Received<[Double]>()
            let fill: [any Worn] = [
                Write(ViewContract.horizontalAlignment, HorizontalAlignment.fill), Write(ViewContract.verticalAlignment, VerticalAlignment.fill),
            ]
            s.start {
                VStack {
                    VStack {
                        ViewFamily.reporting(element, across, fill + [
                            Write(VisualElementContract.maximumWidth, 60), Write(VisualElementContract.height, 30),
                        ], id: "across")
                    }
                    .width(200)
                    Grid {
                        ViewFamily.reporting(element, down, fill + [
                            Write(VisualElementContract.maximumHeight, 40), Write(VisualElementContract.width, 50),
                        ], id: "down")
                    }
                    .columns(.fixed(100))
                    .rows(.fixed(100))
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            let places = { (across.values.last.map(ViewFrameReport.place), down.values.last.map(ViewFrameReport.place)) }
            s.settle { places().0 == [70, 0, 60, 30] && places().1 == [25, 30, 50, 40] }
            s.expect(places().0, [70, 0, 60, 30], "across a stack 200 wide: 60 in its middle")
            s.expect(places().1, [25, 30, 50, 40], "down a cell 100 high: 40 in its middle")
        }
    }

    /// A view with something to say, which assistive technology meets unless the view is left out: a decoration
    /// with no name is met by no one either way.
    @MainActor
    static var named: [any Worn] {
        [Write(VisualElementContract.accessibilityLabel, "Named")]
    }

    /// What a pivot is seen by: a view turned, with a size to take a part of.
    @MainActor
    static var turned: [any Worn] {
        [Write(VisualElementContract.rotation, 30), Write(VisualElementContract.width, 40),
         Write(VisualElementContract.height, 20)]
    }

    /// A press reaches a view, and goes through it to what is beneath once the tree says it ignores input.
    @MainActor
    static func reachable(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).aPressReachesItUnlessItIgnoresInput", proves: [
            VerdictSubject(VisualElementContract.ignoresInput, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let ignores = State(wrappedValue: false)
            s.start {
                VStack {
                    Specimens.view(element, painted(element) + [
                        Write(VisualElementContract.width, 80), Write(VisualElementContract.height, 40),
                        Write(BackgroundElementContract.background, Material.color(.red)),
                        Write(VisualElementContract.ignoresInput, ignores.wrappedValue),
                    ])
                    Button("Ignore") { ignores.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let view = try s.element("specimen")
            try s.settle { try s.reaches(view, at: Point(x: 40, y: 20)) }
            s.expect(try s.reaches(view, at: Point(x: 40, y: 20)), true, "a press reaches it")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.reaches(view, at: Point(x: 40, y: 20)) == false }
            s.expect(try s.reaches(view, at: Point(x: 40, y: 20)), false, "and goes through it once it ignores input")
        }
    }

    /// What `element` paints at the middle of a box of 80 by 40, where a press is read: a host may hand a view
    /// only the presses on what it paints - a figure filled across it, a line through it, a picture.
    @MainActor
    static func painted(_ element: String) -> [any Worn] {
        let red = Brush.solidColor(.red)
        let redFill = Material.color(.red)
        let figure = [Point(x: 20, y: 5), Point(x: 60, y: 5), Point(x: 60, y: 35), Point(x: 20, y: 35)]
        let atItsSize = Write(ContentModeElementContract.contentMode, ContentMode.center)
        return switch element {
        case "Rectangle", "Ellipse", "Capsule": [Write(FilledShapeContract.fill, redFill)]
        case "Line": [
            Write(LineContract.from, Point(x: 0, y: 20)), Write(LineContract.to, Point(x: 80, y: 20)),
            Write(ShapeContract.stroke, red), Write(ShapeContract.lineWidth, 8),
        ]
        case "Polygon": [Write(PointsShapeContract.points, figure), Write(FilledShapeContract.fill, redFill), atItsSize]
        case "Polyline": [Write(PointsShapeContract.points, figure + [figure[0]]), Write(FilledShapeContract.fill, redFill), atItsSize]
        case "Path": [Write(PathContract.geometry, PathGeometry(from: Point(x: 20, y: 5)) { path in
            path.line(to: Point(x: 60, y: 5))
            path.line(to: Point(x: 60, y: 35))
            path.line(to: Point(x: 20, y: 35))
            path.close()
        }), Write(FilledShapeContract.fill, redFill), atItsSize]
        case "Image": [Write(ImageContract.source, "test_dot.png")]
        default: []
        }
    }

    /// A view's frame lands in the state the tree gives it, and again as the tree widens it: where its width,
    /// on its way under the application's motion, comes to.
    @MainActor
    static func framed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsFrameLandsInItsState", proves: [
            VerdictSubject(ViewContract.layoutFrame, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let clock = DriverClock()
            let room = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
            let wide = State(wrappedValue: false)
            s.start(clock: clock) {
                VStack {
                    ViewDressing.framed(Specimens.view(element, [
                        Write(VisualElementContract.width, wide.wrappedValue ? 90 : 60), Write(VisualElementContract.height, 30),
                        Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
                    ]), into: room.projectedValue)
                    Button("Widen") { wide.wrappedValue = true }.id("change")
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            s.settle { room.wrappedValue.width == 60 }
            s.expect(room.wrappedValue, Rect(x: 0, y: 0, width: 60, height: 30))
            try s.perform(.activate, on: s.element("change"))
            // The width travels: a frame of the clock a step, until it has come.
            s.settle {
                clock.now += 16
                s.frame()
                return room.wrappedValue.width == 90
            }
            s.expect(room.wrappedValue, Rect(x: 0, y: 0, width: 90, height: 30), "again where the tree moved it")
        }
    }

    /// The rectangle around what is drawn of a view lands in the state the tree gives it, apart from where its
    /// layout puts it.
    @MainActor
    static func drawnFramed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsDrawnFrameLandsInItsState", proves: [
            VerdictSubject(ViewContract.presentationFrame, on: element),
        ], needs: [VerdictSubject(ViewContract.layoutFrame, on: element)]) { s in
            let placed = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
            let drawn = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
            s.start {
                VStack {
                    ViewDressing.framed(
                        ViewDressing.framed(Specimens.view(element, [
                            Write(VisualElementContract.width, 60), Write(VisualElementContract.height, 30),
                            Write(ViewContract.horizontalAlignment, HorizontalAlignment.start),
                            Write(VisualElementContract.scale, 2),
                        ]), into: placed.projectedValue),
                        into: drawn.projectedValue, drawn: true)
                }
                .alignment(horizontal: .start, vertical: .top)
            }

            s.settle { drawn.wrappedValue.width == 120 && placed.wrappedValue.width == 60 }
            s.expect(drawn.wrappedValue, Rect(x: -30, y: -15, width: 120, height: 60), "twice as large about its middle")
            s.expect(placed.wrappedValue, Rect(x: 0, y: 0, width: 60, height: 30), "where its layout puts it")
        }
    }

    /// A view naming a style takes the values the style gives it.
    @MainActor
    static func styled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).takesTheValuesOfTheStyleItNames", proves: [
            VerdictSubject(StyledElementContract.style, on: element),
        ]) { s in
            s.start {
                StyledPage(inner: Specimens.view(element, [Write(StyledElementContract.style, Name(Styled.key(element)))]))
            }
            let view = try s.element("specimen")

            try s.settle { abs((try s.held(VisualElementContract.opacity, on: view) ?? 1) - 0.5) < 0.01 }
            s.expect(try s.held(VisualElementContract.opacity, on: view), 0.5, within: 0.01, "the style's opacity")
        }
    }
}
